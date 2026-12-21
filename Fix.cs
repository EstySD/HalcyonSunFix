using System;
using System.IO;
using System.IO.Compression;
using System.Net;
using System.Text;
using System.Security.Cryptography;
using System.Diagnostics;
using System.Windows.Forms;
using System.Threading.Tasks;

[assembly: System.Reflection.AssemblyTitle("Halcyon Sun Fix RU")]
[assembly: System.Reflection.AssemblyVersion("1.0.0.0")]

public static class Fix {
    const string Original = "0C0200CFDD9F746526E2CB4A6F59879DB05DFDA9B70C5202C934E143787D687D";
    const string Patched = "B9B8F107E984F3E33101604A0EE31E3933065C43860C1611EA76E1117AF9FAE7";
    const string Game = "AAABBF210B81ECC3F1E3D2E271F1DD405018767459FAA023BD0604FB443A4A37";
    const string Zip = "8F711A0CADD8D9B74A5092C2CC2805A07C5ACE9940D5ACD5E2EAF8007C979B9F";
    const string Url = "https://github.com/dege-diosg/dgVoodoo2/releases/download/v2.87.8/dgVoodoo2_87_8.zip";
    const string Mirror = "https://github.com/EstySD/HalcyonSunFix/releases/download/v1.0.0/dgVoodoo2_87_8.zip";
#if OFFLINE
    const string Title = "Halcyon Sun Fix RU 1.0 • Офлайн";
    const string SourceInfo = "Все файлы уже в комплекте. Интернет не нужен.";
#else
    const string Title = "Halcyon Sun Fix RU 1.0 • Онлайн";
    const string SourceInfo = "Скачаем dgVoodoo с GitHub (9 МБ).";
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
        "3E8EE1BFE948539C0B05761B0F45B6ED240F840724D6726D9C486A44852B4508"};
    static string Hash(byte[] bytes) {
        using(var sha = SHA256.Create()) return BitConverter.ToString(sha.ComputeHash(bytes)).Replace("-","");
    }
    static void Check(bool ok,string reason) { if(!ok) throw new InvalidOperationException(reason); }
    static byte[] Read(string path) {
        Check(File.Exists(path) && (File.GetAttributes(path)&FileAttributes.ReparsePoint)==0,
              "Проверьте файл " + path);
        return File.ReadAllBytes(path);
    }
    static byte[] Entry(ZipArchive zip,string name) {
        using(var input=zip.GetEntry(name).Open())
        using(var output=new MemoryStream()) { input.CopyTo(output); return output.ToArray(); }
    }
    static bool VerifyFolder(string dir) {
        if(!Directory.Exists(dir) || (File.GetAttributes(dir)&FileAttributes.ReparsePoint)!=0 ||
           Directory.GetFileSystemEntries(dir).Length!=Names.Length) return false;
        for(int i=0;i<Names.Length;i++)
            if(Hash(Read(Path.Combine(dir,Names[i])))!=Hashes[i]) return false;
        return true;
    }
    static void Swap(string path,byte[] bytes,string expected) {
        string tmp=path+"."+Guid.NewGuid().ToString("N");
        try {
            File.WriteAllBytes(tmp,bytes);
            Check(Hash(Read(path))==expected,"Лаунчер изменился. Повторите проверку.");
            File.Replace(tmp,path,null);
        } finally { if(File.Exists(tmp)) File.Delete(tmp); }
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
                          "Закройте игру и лаунчер, затем повторите попытку.");
                }
        var original=Read(launcher);
        Check(Hash(original)==(undo?Patched:Original),"Неподдерживаемая версия HSLauncher.exe. Нужна русская версия 2004 года.");
        if(undo) {
            Check(Directory.Exists(hs) && (File.GetAttributes(hs)&FileAttributes.ReparsePoint)==0,"Проверьте папку HS.");
            var backup=Read(Path.Combine(hs,Names[1]));
            Check(Hash(backup)==Original,"Резервная копия лаунчера повреждена.");
            bool clean=VerifyFolder(hs);
            Swap(launcher,backup,Patched);
            if(clean) {
                foreach(string file in Names) File.Delete(Path.Combine(hs,file));
                Directory.Delete(hs);
            } else MessageBox.Show("Лаунчер восстановлен. В папке HS есть изменения, поэтому она сохранена.",Title);
            return;
        }
        byte[] game=Read(Path.Combine(root,"Halcyon Sun.exe"));
        Check(Hash(game)==Game,"Эта версия игры не поддерживается. Файлы не изменены.");
        foreach(string f in new[]{"DDraw.dll","D3DImm.dll"})
            Check(!File.Exists(Path.Combine(root,f)),"В папке игры уже есть "+f+". Сначала уберите прежний графический фикс.");
        var enc=Encoding.GetEncoding(28591);
        byte[] patched=enc.GetBytes(enc.GetString(original).Replace("Halcyon Sun.exe",@"HS\Game.exe".PadRight(15,'\0')));
        Check(Hash(patched)==Patched,"Ошибка проверки исправления.");
        if(Directory.Exists(hs)) {
            Check(VerifyFolder(hs),"Папка HS уже занята. Сохраните её отдельно перед установкой.");
        } else {
            byte[] data=Package();
            Check(Hash(data)==Zip,"Архив dgVoodoo не прошёл проверку. Установка остановлена.");
            string stage=Path.Combine(root,"HS-"+Guid.NewGuid().ToString("N"));
            Directory.CreateDirectory(stage);
            try {
                using(var zip=new ZipArchive(new MemoryStream(data),ZipArchiveMode.Read)) {
                    string cfg=enc.GetString(Entry(zip,"dgVoodoo.conf"))
                        .Replace("FullScreenMode                       = true","FullScreenMode                       = false")
                        .Replace("dgVoodooWatermark                   = true","dgVoodooWatermark                   = false");
                    var files=new[]{game,original,Entry(zip,"MS/x86/DDraw.dll"),Entry(zip,"MS/x86/D3DImm.dll"),enc.GetBytes(cfg+"\r\n")};
                    for(int i=0;i<Names.Length;i++) File.WriteAllBytes(Path.Combine(stage,Names[i]),files[i]);
                }
                Check(VerifyFolder(stage),"Проверка комплекта не пройдена.");
                Directory.Move(stage,hs);
            } finally {
                if(Directory.Exists(stage)) {
                    foreach(string file in Names) File.Delete(Path.Combine(stage,file));
                    Directory.Delete(stage);
                }
            }
        }
        Swap(launcher,patched,Original);
    }

    [STAThread] static void Main() {
        Application.EnableVisualStyles();
        var form=new Form { Text=Title, Width=550, Height=260, StartPosition=FormStartPosition.CenterScreen,
            FormBorderStyle=FormBorderStyle.FixedDialog, MaximizeBox=false, Font=new System.Drawing.Font("Segoe UI",10) };
        var label=new Label { Left=20, Top=16, Width=490, Height=30, Text="Выберите HSLauncher.exe в папке игры" };
        var path=new TextBox { Left=20, Top=49, Width=375, ReadOnly=true };
        var choose=new Button { Left=402, Top=46, Width=108, Height=32, Text="Обзор…" };
        var info=new Label { Left=20, Top=92, Width=490, Height=62, Text="Поддерживается русское издание «Солнце Халкиона» 2004 года." };
        var action=new Button { Left=268, Top=164, Width=242, Height=38, Text="Установить", Enabled=false };
        var play=new Button { Left=20, Top=164, Width=228, Height=38, Text="Запустить лаунчер", Visible=false };
        form.Controls.AddRange(new Control[]{label,path,choose,info,action,play});
        bool undo=false, busy=false;
        Action<string> select=folder=>{
            path.Text=folder;
            action.Enabled=play.Visible=false;
            try {
                string hash=Hash(Read(Path.Combine(folder,"HSLauncher.exe")));
                undo=hash==Patched;
                Check(undo || hash==Original,"Эта версия лаунчера не поддерживается.");
                action.Text=undo?"Удалить исправление":"Установить исправление";
                info.Text=undo?"Исправление установлено. Для игры откройте лаунчер. Удаление вернёт исходный лаунчер.":SourceInfo+" Сохраним оригинал и обновим лаунчер. Сохранения останутся на месте.";
                action.Enabled=true;
                play.Visible=undo;
            } catch(Exception e) { info.Text=e.Message; }
        };
        choose.Click+=(s,e)=>{
            using(var dlg=new OpenFileDialog { Filter="Лаунчер игры|HSLauncher.exe",Title=label.Text,RestoreDirectory=true })
                if(dlg.ShowDialog()==DialogResult.OK) select(Path.GetDirectoryName(dlg.FileName));
        };
        play.Click+=(s,e)=>{
            try { Process.Start(new ProcessStartInfo(Path.Combine(path.Text,"HSLauncher.exe")){WorkingDirectory=path.Text}); form.Close(); }
            catch(Exception err) { MessageBox.Show(err.Message,Title); }
        };
        form.FormClosing+=(s,e)=>{e.Cancel=busy;};
        action.Click+=async(s,e)=>{
            string root=path.Text;
            busy=true;
            choose.Enabled=action.Enabled=play.Enabled=false;
            info.Text=undo?"Восстанавливаем лаунчер…":"Подготавливаем dgVoodoo и проверяем файлы…";
            try {
                await Task.Run(()=>Apply(root,undo));
                select(root);
                if(!undo) info.Text="Исходный лаунчер восстановлен.";
            } catch(Exception err) {
                select(root);
                MessageBox.Show(err is WebException?"Оба источника недоступны. Скачайте HalcyonSunFix-Offline.exe из раздела Releases.":err.Message,Title,MessageBoxButtons.OK,MessageBoxIcon.Warning);
            } finally { busy=false; choose.Enabled=play.Enabled=true; }
        };
        if(File.Exists(Path.Combine(Application.StartupPath,"HSLauncher.exe"))) select(Application.StartupPath);
        Application.Run(form);
    }
}
