using System;
using System.IO;
using System.IO.Compression;
using System.Net;
using System.Text;
using System.Security.Cryptography;
using System.Diagnostics;
using System.Windows.Forms;
using System.Threading.Tasks;

[assembly: System.Reflection.AssemblyTitle("Halcyon Sun Fix")]
[assembly: System.Reflection.AssemblyVersion("1.2.0.0")]

public static class Fix {
    static bool ru=System.Globalization.CultureInfo.CurrentUICulture.TwoLetterISOLanguageName=="ru";
    static string T(string russian,string english) { return ru?russian:english; }
    const string Intl="383B8B5E72BC9400B47495242123BAA021881B3E9339F849FCC357BE14E6A72D";
    const string IntlPatched="CC1321B097DD987245C646D6F5036A94AB3608497514955993DEB6DCA59653D9";
    const string Krbdzskl="BD51E09310CEC7BAD81D9EF6CA02AF34769F4A8872F7BD3C493BD14BD76D3BEB";
    const string KrbdzsklPatched="2B836124B682001B13F5B86B67F15F9B4E47ABAF033D39BD0BD275A4581E9618";
    const string En="B026DBDF0D5D9D6E022F1099929F0BDCD11C19FC1004F67C4E8979A7BE7A6026";
    const string De="6F3B718C4169F1C75FCE819E97E6F6305232769A0BC02A98DECEECBFB8F5394F";
    const string Original = "0C0200CFDD9F746526E2CB4A6F59879DB05DFDA9B70C5202C934E143787D687D";
    const string Patched = "B9B8F107E984F3E33101604A0EE31E3933065C43860C1611EA76E1117AF9FAE7";
    const string Game = "AAABBF210B81ECC3F1E3D2E271F1DD405018767459FAA023BD0604FB443A4A37";
    const string Zip = "8F711A0CADD8D9B74A5092C2CC2805A07C5ACE9940D5ACD5E2EAF8007C979B9F";
    const string Url = "https://github.com/dege-diosg/dgVoodoo2/releases/download/v2.87.8/dgVoodoo2_87_8.zip";
    const string Mirror = "https://github.com/EstySD/HalcyonSunFix/releases/download/v1.0.0/dgVoodoo2_87_8.zip";
#if OFFLINE
    static string Title { get { return "Halcyon Sun Fix 1.2 • " + T("Офлайн","Offline"); } }
    static string SourceInfo { get { return T("Все файлы уже в комплекте. Интернет не нужен.","Includes all required files. No internet needed."); } }
#else
    static string Title { get { return "Halcyon Sun Fix 1.2 • " + T("Онлайн","Online"); } }
    static string SourceInfo { get { return T("Скачаем dgVoodoo с GitHub (9 МБ).","Downloads dgVoodoo from GitHub (9 MB)."); } }
    sealed class DownloadClient : WebClient {
        protected override WebRequest GetWebRequest(Uri uri) {
            var request=base.GetWebRequest(uri);
            request.Timeout=20000;
            var http=request as HttpWebRequest;
            if(http!=null) http.ReadWriteTimeout=20000;
            return request;
        }
    }
#endif
    static byte[] Package() {
#if OFFLINE
        using(var input=typeof(Fix).Assembly.GetManifestResourceStream("dgVoodoo.zip"))
        using(var output=new MemoryStream()) {
            input.CopyTo(output);
            return output.ToArray();
        }
#else
        ServicePointManager.SecurityProtocol=SecurityProtocolType.Tls12;
        using(var client=new DownloadClient()) {
            client.Headers[HttpRequestHeader.UserAgent]="HalcyonSunFix/1.0";
            try {
                var data=client.DownloadData(Url);
                if(Hash(data)==Zip) return data;
            } catch(WebException) { /* Retry the pinned release mirror. */ }
            return client.DownloadData(Mirror);
        }
#endif
    }
    static readonly string[] Names = {"Game.exe","HSLauncher.original","DDraw.dll","D3DImm.dll","dgVoodoo.conf"};
    static readonly string[] Hashes = {Game,Original,
        "3CA5E2EA7CBCB9565D9D6A4BB4030C83C06170052A9B4F3552274C5360024AB7",
        "930E9061F3A476B9A7B33ED80DF44AE8A9A9A712D05A3E3E2F07A4B22E9C8B74",
        "01420E3E783893970A8F9E1C4833D58AC52FD53ABEAFB3B26028AC8A57FB76F8"};
    // v1.1.0 generated configuration without fake fullscreen; accepted only for a clean upgrade/removal.
    const string LegacyConfig="3E8EE1BFE948539C0B05761B0F45B6ED240F840724D6726D9C486A44852B4508";
    static string Hash(byte[] bytes) {
        using(var sha = SHA256.Create()) return BitConverter.ToString(sha.ComputeHash(bytes)).Replace("-","");
    }
    static void Check(bool ok,string reason) { if(!ok) throw new InvalidOperationException(reason); }
    static byte[] Read(string path) {
        Check(File.Exists(path) && (File.GetAttributes(path)&FileAttributes.ReparsePoint)==0,
              T("Проверьте файл ","Check this file: ") + path);
        return File.ReadAllBytes(path);
    }
    static byte[] Entry(ZipArchive zip,string name) {
        using(var input=zip.GetEntry(name).Open())
        using(var output=new MemoryStream()) { input.CopyTo(output); return output.ToArray(); }
    }
    static byte[] Config(byte[] package,Encoding enc) {
        using(var zip=new ZipArchive(new MemoryStream(package),ZipArchiveMode.Read)) {
            string cfg=enc.GetString(Entry(zip,"dgVoodoo.conf"))
                .Replace("FullScreenMode                       = true","FullScreenMode                       = false")
                .Replace("dgVoodooWatermark                   = true","dgVoodooWatermark                   = false")
                .Replace("FullscreenAttributes                 = \r\n","FullscreenAttributes                 = fake\r\n");
            return enc.GetBytes(cfg+"\r\n");
        }
    }
    static bool VerifyFolder(string dir,string gameHash,string launcherHash,bool legacyConfig=false) {
        if(!Directory.Exists(dir) || (File.GetAttributes(dir)&FileAttributes.ReparsePoint)!=0 ||
           Directory.GetFileSystemEntries(dir).Length!=Names.Length) return false;
        for(int i=0;i<Names.Length;i++) {
            string file=Path.Combine(dir,Names[i]);
            string expected=i==0?gameHash:i==1?launcherHash:Hashes[i];
            if(!File.Exists(file) || (File.GetAttributes(file)&FileAttributes.ReparsePoint)!=0) return false;
            string actual=Hash(Read(file));
            if(actual!=expected && !(legacyConfig && i==4 && actual==LegacyConfig)) return false;
        }
        return true;
    }
    static void Swap(string path,byte[] bytes,string expected) {
        string tmp=path+"."+Guid.NewGuid().ToString("N");
        try {
            File.WriteAllBytes(tmp,bytes);
            Check(Hash(Read(path))==expected,T("Лаунчер изменился. Повторите проверку.","Launcher changed. Please try again."));
            File.Replace(tmp,path,null);
        } finally { if(File.Exists(tmp)) File.Delete(tmp); }
    }
    // Only change factory settings. An edited configuration always belongs to the player.
    static Action SetMouse(string root,bool undo) {
        string file=Path.Combine(root,"Configuration.cfg");
        if(!File.Exists(file)) return null;
        var enc=Encoding.GetEncoding(28591);
        byte[] before=Read(file);
        string text=enc.GetString(before);
        const string suffix="\r\nJR_CfgOptMouse ( 1 )\r\n";
        if(undo && !text.EndsWith(suffix,StringComparison.Ordinal)) return null;
        string stock=undo?text.Substring(0,text.Length-suffix.Length):text;
        string digest=Hash(enc.GetBytes(stock));
        if(digest!="07AF0A81E1F8353FCA8F21746C44CFB964BBA76D5B8FE8C34A128BE938999C04" &&
           digest!="1F79540D93AA72EC4259501DBEBD7CBEA4092430F9ACDA96A8D853C1E155D07E") return null;
        return Change(file,before,enc.GetBytes(undo?stock:stock+suffix));
    }

    static Action Change(string path,byte[] before,byte[] after) {
        Swap(path,after,Hash(before));
        return ()=>Swap(path,before,Hash(after));
    }

    // Some discs override the launcher's built-in path with a separate file.
    static Action SetEpisodePath(string root,bool undo) {
        string file=Path.Combine(root,"epexe.dat");
        if(!File.Exists(file)) return null;
        byte[] before=Read(file);
        string from=undo?"HS\\Game.exe":"Halcyon Sun.exe";
        string to=undo?"Halcyon Sun.exe":"HS\\Game.exe";
        if(Encoding.ASCII.GetString(before)!="\""+from+"\"\r\n") {
            Check(undo,T("Нестандартный epexe.dat. Верните оригинал.","Custom epexe.dat. Restore the original file first."));
            return null;
        }
        return Change(file,before,Encoding.ASCII.GetBytes("\""+to+"\"\r\n"));
    }

    static void UpdateLauncher(string root,string launcher,byte[] data,string expected,bool intl,bool undo) {
        Action revertPath=null, revertMouse=null;
        try {
            if(intl) {
                revertPath=SetEpisodePath(root,undo);
                revertMouse=SetMouse(root,undo);
            }
            Swap(launcher,data,expected);
        } catch {
            try { if(revertMouse!=null) revertMouse(); }
            finally { if(revertPath!=null) revertPath(); }
            throw;
        }
    }
    public static void Apply(string root,bool undo) {
        var launcher=Path.Combine(root,"HSLauncher.exe");
        var hs=Path.Combine(root,"HS");
        foreach(string name in new[]{"HSLauncher","Game","Halcyon Sun","MProfile"})
            foreach(var proc in Process.GetProcessesByName(name))
                using(proc) {
                    string exe;
                    try { exe=proc.MainModule.FileName; } catch { continue; }
                    Check(!exe.StartsWith(root.TrimEnd('\\')+"\\",StringComparison.OrdinalIgnoreCase),
                          T("Закройте игру и лаунчер, затем повторите попытку.","Close the game and launcher, then try again."));
                }
        var original=Read(launcher);
        string current=Hash(original);
        bool alternate=current==Krbdzskl || current==KrbdzsklPatched;
        bool intl=alternate || current==Intl || current==IntlPatched;
        string originalHash=alternate?Krbdzskl:intl?Intl:Original;
        string patchedHash=alternate?KrbdzsklPatched:intl?IntlPatched:Patched;
        Check(current==(undo?patchedHash:originalHash),T("Неподдерживаемая версия HSLauncher.exe.","Unsupported HSLauncher.exe version."));
        if(undo) {
            Check(Directory.Exists(hs) && (File.GetAttributes(hs)&FileAttributes.ReparsePoint)==0,T("Проверьте папку HS.","Check the HS folder."));
            var backup=Read(Path.Combine(hs,Names[1]));
            Check(Hash(backup)==originalHash,T("Резервная копия лаунчера повреждена.","The launcher backup is damaged."));
            bool clean=VerifyFolder(hs,File.Exists(Path.Combine(root,"Halcyon Sun.exe"))?Hash(Read(Path.Combine(root,"Halcyon Sun.exe"))):"",originalHash,true);
            UpdateLauncher(root,launcher,backup,patchedHash,intl,true);
            if(clean) {
                foreach(string file in Names) File.Delete(Path.Combine(hs,file));
                Directory.Delete(hs);
            } else MessageBox.Show(T("Лаунчер восстановлен. В папке HS есть изменения, поэтому она сохранена.","Launcher restored. The modified HS folder was kept."),Title);
            return;
        }
        byte[] game=Read(Path.Combine(root,"Halcyon Sun.exe"));
        string gameHash=Hash(game);
        bool supportedGame = alternate ? gameHash==En : intl ? gameHash==En || gameHash==De : gameHash==Game;
        Check(supportedGame,T("Эта версия игры не поддерживается. Файлы не изменены.","Unsupported game and launcher combination. No files changed."));
        foreach(string f in new[]{"DDraw.dll","D3DImm.dll"})
            Check(!File.Exists(Path.Combine(root,f)),T("В папке игры уже есть ","Game folder already contains ")+f+T(". Сначала уберите прежний графический фикс.",". Move the previous graphics fix first."));
        var enc=Encoding.GetEncoding(28591);
        byte[] patched=enc.GetBytes(enc.GetString(original).Replace("Halcyon Sun.exe",@"HS\Game.exe".PadRight(15,'\0')));
        Check(Hash(patched)==patchedHash,T("Ошибка проверки исправления.","Patch verification failed."));
        if(Directory.Exists(hs)) {
            Check(VerifyFolder(hs,gameHash,originalHash,true),T("Папка HS уже занята. Сохраните её отдельно перед установкой.","The HS folder is in use. Back it up separately first."));
            string config=Path.Combine(hs,Names[4]);
            if(Hash(Read(config))==LegacyConfig) {
                byte[] data=Package();
                Check(Hash(data)==Zip,T("Архив dgVoodoo не прошёл проверку. Установка остановлена.","The dgVoodoo archive failed verification. Installation stopped."));
                Swap(config,Config(data,enc),LegacyConfig);
            }
        } else {
            byte[] data=Package();
            Check(Hash(data)==Zip,T("Архив dgVoodoo не прошёл проверку. Установка остановлена.","The dgVoodoo archive failed verification. Installation stopped."));
            string stage=Path.Combine(root,"HS-"+Guid.NewGuid().ToString("N"));
            Directory.CreateDirectory(stage);
            try {
                using(var zip=new ZipArchive(new MemoryStream(data),ZipArchiveMode.Read)) {
                    var files=new[]{game,original,Entry(zip,"MS/x86/DDraw.dll"),Entry(zip,"MS/x86/D3DImm.dll"),Config(data,enc)};
                    for(int i=0;i<Names.Length;i++) File.WriteAllBytes(Path.Combine(stage,Names[i]),files[i]);
                }
                Check(VerifyFolder(stage,gameHash,originalHash),T("Проверка комплекта не пройдена.","File verification failed."));
                Directory.Move(stage,hs);
            } finally {
                if(Directory.Exists(stage)) {
                    foreach(string file in Names) File.Delete(Path.Combine(stage,file));
                    Directory.Delete(stage);
                }
            }
        }
        UpdateLauncher(root,launcher,patched,originalHash,intl,false);
    }

    public static ProcessStartInfo Episode(string root,int number) {
        root=Path.GetFullPath(root);
        string flow=String.Format(System.Globalization.CultureInfo.InvariantCulture,"ep{0:00}.flo",number);
        Check(number>=1 && number<=12 && File.Exists(Path.Combine(root,"data","game",flow)),
              T("Нет файла эпизода: ","Missing episode file: ")+flow);
        string dir=Path.Combine(root,"HS");
        string hash=Hash(Read(Path.Combine(dir,"Game.exe")));
        Check(hash==Game || hash==En || hash==De,T("Неизвестная версия игры.","Unknown game build."));
        for(int i=2;i<=3;i++)
            Check(Hash(Read(Path.Combine(dir,Names[i])))==Hashes[i],T("Проверьте библиотеку ","Check library ")+Names[i]);
        return new ProcessStartInfo(Path.Combine(dir,"Game.exe"),"/flow:"+flow+" /dev:hal"){
            WorkingDirectory=root, UseShellExecute=false
        };
    }

    [STAThread] static void Main() {
        Application.EnableVisualStyles();
        var form=new Form { Text=Title, Width=550, Height=260, StartPosition=FormStartPosition.CenterScreen,
            FormBorderStyle=FormBorderStyle.FixedDialog, MaximizeBox=false, Font=new System.Drawing.Font("Segoe UI",10) };
        var label=new Label { Left=20, Top=16, Width=370, Height=30, Text=T("Выберите HSLauncher.exe в папке игры","Select HSLauncher.exe in your game folder") };
        var path=new TextBox { Left=20, Top=49, Width=375, ReadOnly=true };
        var choose=new Button { Left=402, Top=46, Width=108, Height=32, Text=T("Обзор…","Browse…") };
        var info=new Label { Left=20, Top=92, Width=490, Height=62, Text=T("Поддерживаются английское, немецкое и русское издания.","Supported editions: English, German and Russian.") };
        var action=new Button { Left=268, Top=164, Width=242, Height=38, Text=T("Установить","Install"), Enabled=false };
        var play=new Button { Left=20, Top=164, Width=228, Height=38, Text=T("Запустить лаунчер","Open launcher"), Visible=false };
        var lang=new ComboBox { Left=402, Top=10, Width=108, DropDownStyle=ComboBoxStyle.DropDownList };
        lang.Items.AddRange(new object[]{"English","Русский"});
        lang.SelectedIndex=ru?1:0;
        var episode=new NumericUpDown { Left=165,Top=222,Minimum=1,Maximum=12,Value=1,Width=83 };
        var caption=new Label { Left=20,Top=224,Width=140,Text=T("Эпизод","Episode") };
        var start=new Button { Left=268,Top=215,Width=242,Height=38,Text=T("Начать эпизод","Start episode") };
        form.Controls.AddRange(new Control[]{lang,label,path,choose,info,action,play,episode,caption,start});
        bool undo=false, busy=false;
        Action<string> select=folder=>{
            path.Text=folder;
            action.Enabled=play.Visible=false;
            form.Height=260;
            episode.Visible=caption.Visible=start.Visible=false;
            try {
                string hash=Hash(Read(Path.Combine(folder,"HSLauncher.exe")));
                undo=hash==Patched || hash==IntlPatched || hash==KrbdzsklPatched;
                Check(undo || hash==Original || hash==Intl || hash==Krbdzskl,T("Эта версия лаунчера не поддерживается.","Unsupported HSLauncher.exe version."));
                action.Text=undo?T("Удалить исправление","Remove fix"):T("Установить исправление","Install fix");
                info.Text=SourceInfo+T(" Сохраним лаунчер. Для стандартных настроек EN и DE включим мышь."," Launcher backup included. Stock EN and DE settings will use mouse input.");
                action.Enabled=true;
                play.Visible=undo;
                if(undo) {
                    form.Height=310;
                    episode.Visible=caption.Visible=start.Visible=true;
                    info.Text=T("Для продолжения откройте лаунчер. Если он зависает, запустите эпизод с начала.",
                                "Open the launcher to resume. If it hangs, start an episode directly from the beginning.");
                }
            } catch(Exception e) { info.Text=e.Message; }
        };
        lang.SelectedIndexChanged+=(s,e)=>{
            ru=lang.SelectedIndex==1;
            form.Text=Title;
            caption.Text=T("Эпизод","Episode");
            start.Text=T("Начать эпизод","Start episode");
            label.Text=T("Выберите HSLauncher.exe в папке игры","Select HSLauncher.exe in your game folder");
            choose.Text=T("Обзор…","Browse…");
            play.Text=T("Запустить лаунчер","Open launcher");
            action.Text=T("Установить","Install");
            info.Text=T("Поддерживаются английское, немецкое и русское издания.","Supported editions: English, German and Russian.");
            if(path.Text.Length>0) select(path.Text);
        };
        choose.Click+=(s,e)=>{
            using(var dlg=new OpenFileDialog { Filter=T("Лаунчер игры|HSLauncher.exe","Game launcher|HSLauncher.exe"),Title=label.Text,RestoreDirectory=true })
                if(dlg.ShowDialog()==DialogResult.OK) select(Path.GetDirectoryName(dlg.FileName));
        };
        play.Click+=(s,e)=>{
            try { Process.Start(new ProcessStartInfo(Path.Combine(path.Text,"HSLauncher.exe")){WorkingDirectory=path.Text}); form.Close(); }
            catch(Exception err) { MessageBox.Show(err.Message,Title); }
        };
        start.Click+=(s,e)=>{
            if(MessageBox.Show(form,T("Начать эпизод заново? Игра может заменить текущую точку продолжения.",
                "Start from the beginning of this episode? The game may overwrite your current checkpoint."),
                Title,MessageBoxButtons.YesNo,MessageBoxIcon.Question,MessageBoxDefaultButton.Button2)!=DialogResult.Yes) return;
            try { Process.Start(Episode(path.Text,(int)episode.Value)); form.Close(); }
            catch(Exception err) { MessageBox.Show(err.Message,Title); }
        };
        form.FormClosing+=(s,e)=>{e.Cancel=busy;};
        action.Click+=async(s,e)=>{
            string root=path.Text;
            busy=true;
            start.Enabled=lang.Enabled=choose.Enabled=action.Enabled=play.Enabled=false;
            info.Text=undo?T("Восстанавливаем лаунчер…","Restoring the launcher…"):T("Подготавливаем dgVoodoo и проверяем файлы…","Preparing dgVoodoo and verifying files…");
            try {
                await Task.Run(()=>Apply(root,undo));
                select(root);
                if(!undo) info.Text=T("Исходный лаунчер восстановлен.","Original launcher restored.");
            } catch(Exception err) {
                select(root);
                MessageBox.Show(err is WebException?T("Оба источника недоступны. Скачайте HalcyonSunFix-Offline.exe из раздела Releases.","Both downloads failed. Get HalcyonSunFix-Offline.exe from Releases."):err.Message,Title,MessageBoxButtons.OK,MessageBoxIcon.Warning);
            } finally { busy=false; start.Enabled=lang.Enabled=choose.Enabled=play.Enabled=true; }
        };
        if(File.Exists(Path.Combine(Application.StartupPath,"HSLauncher.exe"))) select(Application.StartupPath);
        Application.Run(form);
    }
}
