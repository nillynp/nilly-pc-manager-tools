using System;
using System.IO;
using System.Text;
using System.Security.Cryptography;
using System.Windows.Forms;
using NillyShellAI;
using NillyHub;

namespace NillyPC
{
    public sealed class PCProfile : IDisposable
    {
        private readonly FileStream _lease;
        private readonly string _owner="";
        public static PCProfile Current {get; private set;}
        private readonly System.Collections.Generic.Dictionary<string,string> guest = new System.Collections.Generic.Dictionary<string,string>();
        private readonly System.Collections.Generic.HashSet<string> damaged = new System.Collections.Generic.HashSet<string>();
        private readonly string guestId=Guid.NewGuid().ToString("N");
        private string guestTempPath;
        public bool ReloadProfile { get; private set; }

        public bool Member {
            get {
                if(_owner=="" || _lease==null || !AccountScope.CanPersist || _owner!=AccountScope.Key) return false;
                string current;
                return HubIdentity.Load(out current)!="" && current==_owner;
            }
        }
        private string ThemePath {
            get { return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"NillyHub","profiles",_owner,"suite.theme"); }
        }
        public void ChangeTheme(){
            Dark=!Dark;
            if(!Member) return;
            try {
                Directory.CreateDirectory(Path.GetDirectoryName(ThemePath));
                WriteAtomic(ThemePath,Encoding.ASCII.GetBytes(Dark ? "dark" : "light"));
            } catch(IOException) {} catch(UnauthorizedAccessException) {}
        }
        private static void WriteAtomic(string file, byte[] data) {
            string tmp=Path.Combine(Path.GetDirectoryName(file),Guid.NewGuid().ToString("N")+".tmp");
            try {
                File.WriteAllBytes(tmp,data);
                if(File.Exists(file)) File.Replace(tmp,file,null);
                else File.Move(tmp,file);
            } finally { if(File.Exists(tmp))File.Delete(tmp); }
        }
        private byte[] Entropy(string path) {
            return Encoding.UTF8.GetBytes("NillyPC|"+_owner+"|"+Path.GetFileName(path));
        }
        private void WritePrivate(string path,byte[] plain) {
            try {
                if(!Member)throw new UnauthorizedAccessException();
                WriteAtomic(path, ProtectedData.Protect(plain,Entropy(path),DataProtectionScope.CurrentUser));
            } finally { Array.Clear(plain,0,plain.Length); }
        }
        private byte[] ReadPrivate(string path) {
            if(!Member)throw new UnauthorizedAccessException();
            return ProtectedData.Unprotect(File.ReadAllBytes(path),Entropy(path),DataProtectionScope.CurrentUser);
        }
        public bool Dark {get;private set;}
        public bool SignedInElsewhere {get{return _lease!=null && _owner=="" && HubIdentity.Load()!="";}}
        public bool Expired {get{return _owner!="" && !Member;}}
        public string ToolDirectory {
            get {
                if(Expired) throw new UnauthorizedAccessException();
                string path=Member ? Path.Combine(Root,"helper") : Path.Combine(Path.GetTempPath(),"PC-"+guestId);
                if(!Member) guestTempPath=path;
                return Directory.CreateDirectory(path).FullName;
            }
        }
        private string Root {get{return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"NillyPCManager","profiles",_owner);}}
        public string Read(string key){
            if(key!="notes" && key!="codes") throw new ArgumentException();
            if(_owner=="")return guest.ContainsKey(key)?guest[key]:"";
            var file=Path.Combine(Root,key+".bin");
            if(!Member)throw new UnauthorizedAccessException();
            if(!File.Exists(file))return "";
            try {
                byte[] buf=ReadPrivate(file);
                try{return Encoding.UTF8.GetString(buf);}finally{Array.Clear(buf,0,buf.Length);}
            } catch { damaged.Add(key);throw; }
        }
        public bool Write(string key,string value){
            if((key!="notes" && key!="codes")||damaged.Contains(key)||value==null)return false;
            if(_owner==""){guest[key]=value;return true;}
            if(!Member)return false;
            try{
                Directory.CreateDirectory(Root);
                WritePrivate(Path.Combine(Root,key+".bin"),Encoding.UTF8.GetBytes(value));
                return true;
            }catch(IOException){}catch(UnauthorizedAccessException){}catch(CryptographicException){}
            return false;
        }
        public PCProfile(){
            Dark=true;
            Current=this;
            try{ _lease=AccountScope.Open(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),true); }
            catch(IOException){}catch(UnauthorizedAccessException){}
            if(_lease!=null && AccountScope.CanPersist)_owner=AccountScope.Key;
            if(!Member){_owner="";return;}
            try{
                if(File.Exists(ThemePath)) Dark=File.ReadAllText(ThemePath).Trim()!="light";
            } catch(IOException){} catch(UnauthorizedAccessException){}
        }
        public void Dispose(){
            guest.Clear();
            if(_lease!=null)_lease.Dispose();
            if(!string.IsNullOrEmpty(guestTempPath) && Directory.Exists(guestTempPath)) {
                try { Directory.Delete(guestTempPath,true); } catch {}
            }
        }
        private sealed class WindowOwner:IWin32Window {
            public IntPtr Handle {get;set;}
        }
        public static bool SignedIn(){return HubIdentity.Load()!="";}
        public static byte[] GoogleImage(){
            using(var ms=new MemoryStream()){
                AkButton.googleMark.Value.Save(ms,System.Drawing.Imaging.ImageFormat.Png);
                return ms.ToArray();
            }
        }
        public void ManageAccount(IntPtr hwnd,string intent) {
            SuiteMenu.Dispatch(intent,delegate{ManageAccount(hwnd);},null);
        }
        private void ManageAccount(IntPtr hwnd) {
            var owner=new WindowOwner{Handle=hwnd};
            if(_lease==null) {
                MessageBox.Show(owner,"Ο λογαριασμός δεν είναι διαθέσιμος. Άνοιξε ξανά την εφαρμογή αφού κλείσεις το παράθυρο σύνδεσης της σουίτας.","Nilly PC Manager");
                return;
            }
            bool available=false;
            
            try {
                available=AccountScope.Change(_lease,delegate {
                    using(var dialog=new AccountDialog(Dark,1f,HubIdentity.Load(),delegate(string value,string scope){
                        if(value=="")HubIdentity.Forget();else HubIdentity.Remember(value,scope);
                    },HubIdentity.Post)) dialog.ShowDialog(owner);
                    return true;
                });
            } catch(IOException){} catch(UnauthorizedAccessException){}
            string next;
            HubIdentity.Load(out next);
            if(next!=_owner || (next!="" && !Member) ) {
                ReloadProfile=true;

                
                return;
            }
            
            if(!available) MessageBox.Show(owner,"Δεν άνοιξε ο λογαριασμός. Έλεγξε αν υπάρχει ήδη ανοιχτό παράθυρο σύνδεσης.","Nilly PC Manager");
        }
    }
}

namespace NillyPC
{
    // One immutable list per scan. Never recursively delete a folder or newly created files.
    public sealed class CleanupPlan {
        public sealed class Entry {
            public string Category {get;internal set;}
            public string Path {get;internal set;}
            public long Bytes {get;internal set;}
            public DateTime Modified {get;internal set;}
            public override string ToString(){return Path+"    ("+Math.Ceiling(Bytes/1024d).ToString("N0")+" KB)";}
        }
        public readonly System.Collections.Generic.List<Entry> Files=new System.Collections.Generic.List<Entry>();
        public long RemovedBytes;
        public int Removed,Skipped;
        public long Size(string category) {
            long sum=0;
            foreach(var e in Files)if(e.Category==category)sum+=e.Bytes;
            return sum;
        }
        public int Count(string category) {
            int sum=0;
            foreach(var e in Files)if(e.Category==category)sum++;
            return sum;
        }
        static bool Regular(DirectoryInfo dir) {
            for(;dir!=null;dir=dir.Parent)
                if(!dir.Exists || (dir.Attributes & FileAttributes.ReparsePoint)!=0)return false;
            return true;
        }
        static bool Eligible(FileInfo f) {
            return f.Exists && f.Length>0 && (f.Attributes & (FileAttributes.System|FileAttributes.ReparsePoint|FileAttributes.ReadOnly))==0;
        }
        private void ScanRoot(string kind,string path) {
            if(string.IsNullOrEmpty(path) || !Directory.Exists(path))return;
            var root=new DirectoryInfo(path);
            if(root.Parent==null || !Regular(root))return;
            var queue=new System.Collections.Generic.Stack<DirectoryInfo>();
            queue.Push(root);
            DateTime cutoff=DateTime.UtcNow.AddDays(kind=="Temp"?-7:-1);
            while(queue.Count>0){
                var folder=queue.Pop();
                try {
                    if(!Regular(folder))continue;
                    foreach(var f in folder.GetFiles()){
                        try {
                            if(!Eligible(f) || f.LastWriteTimeUtc>=cutoff)continue;
                            if(kind=="Temp" && !System.Text.RegularExpressions.Regex.IsMatch(f.Extension,@"^\.(tmp|temp|log|dmp)$",System.Text.RegularExpressions.RegexOptions.IgnoreCase))continue;
                            Files.Add(new Entry{Category=kind,Path=f.FullName,Bytes=f.Length,Modified=f.LastWriteTimeUtc});
                        }catch(IOException){}catch(UnauthorizedAccessException){}
                    }
                    foreach(var child in folder.GetDirectories()){
                        if((child.Attributes & (FileAttributes.ReparsePoint|FileAttributes.System))!=0)continue;
                        if(kind=="Temp" && child.Name.StartsWith("Nilly",StringComparison.OrdinalIgnoreCase))continue;
                        queue.Push(child);
                    }
                } catch(IOException){}catch(UnauthorizedAccessException){}
            }
        }
        public static System.Threading.Tasks.Task<CleanupPlan> Scan(string temp,string[] browsers,string ai,string[] dev,string[] music) {
            return System.Threading.Tasks.Task.Factory.StartNew(delegate{
                var plan=new CleanupPlan();
                plan.ScanRoot("Temp",temp);
                foreach(var path in browsers)plan.ScanRoot("Browsers",path);
                plan.ScanRoot("ChromeAI",ai);
                foreach(var path in dev)plan.ScanRoot("Dev",path);
                foreach(var path in music)plan.ScanRoot("Spotify",path);
                return plan;
            });
        }
        public System.Threading.Tasks.Task<CleanupPlan> Clean(string[] selected) {
            return System.Threading.Tasks.Task.Factory.StartNew(delegate{
                var result=new CleanupPlan();
                foreach(var entry in Files){
                    if(Array.IndexOf(selected,entry.Category)<0){result.Files.Add(entry);continue;}
                    var f=new FileInfo(entry.Path);
                    try {
                        if(Regular(f.Directory) && Eligible(f) && f.LastWriteTimeUtc==entry.Modified && f.Length==entry.Bytes){
                            f.Delete();
                            result.Removed++;
                            result.RemovedBytes+=entry.Bytes;
                            continue;
                        }
                    }catch(IOException){}catch(UnauthorizedAccessException){}
                    result.Skipped++;
                }
                return result;
            });
        }
    }
}
