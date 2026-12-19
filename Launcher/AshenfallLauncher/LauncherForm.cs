using System.Diagnostics;
using System.IO.Compression;
using System.Net.Http.Headers;
using System.Security.Cryptography;
using System.Text.Json;

namespace AshenfallLauncher;
public sealed class LauncherForm : Form {
 const string Api="https://api.github.com/repos/Farmville2021x/Ashenfall/releases/latest";
 const string ExeName="Ashenfall.exe";
 static readonly HttpClient Http=CreateHttp();
 readonly string install=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"Ashenfall","Game");
 readonly Label status=new(){AutoSize=true,Text="Ready."};
 readonly ProgressBar progress=new(){Width=440,Height=18};
 readonly Button action=new(){Text="Check for updates",Width=160,Height=38};
 static HttpClient CreateHttp(){var c=new HttpClient();c.DefaultRequestHeaders.UserAgent.Add(new ProductInfoHeaderValue("AshenfallLauncher","0.2"));return c;}
 public LauncherForm(){
  Text="Ashenfall Launcher";Width=520;Height=230;FormBorderStyle=FormBorderStyle.FixedDialog;MaximizeBox=false;StartPosition=FormStartPosition.CenterScreen;BackColor=Color.FromArgb(22,24,30);ForeColor=Color.White;
  var title=new Label{Text="ASHENFALL",Font=new Font("Segoe UI",22,FontStyle.Bold),AutoSize=true,ForeColor=Color.Gainsboro,Left=24,Top=20};
  status.Left=26;status.Top=83;progress.Left=26;progress.Top=112;action.Left=316;action.Top=145;action.Click+=async(_,_)=>await UpdateAndLaunch();
  Controls.AddRange([title,status,progress,action]);
 }
 async Task UpdateAndLaunch(){
  action.Enabled=false;progress.Value=0;
  try{
   status.Text="Checking latest release...";
   using var response=await Http.GetAsync(Api);response.EnsureSuccessStatusCode();
   using var doc=JsonDocument.Parse(await response.Content.ReadAsStringAsync());var release=doc.RootElement;
   string version=(release.GetProperty("tag_name").GetString()??"").TrimStart('v');
   var assets=release.GetProperty("assets").EnumerateArray().ToList();
   var zip=assets.FirstOrDefault(a=>(a.GetProperty("name").GetString()??"").Equals("Ashenfall-Windows-x64.zip",StringComparison.OrdinalIgnoreCase));
   var sums=assets.FirstOrDefault(a=>(a.GetProperty("name").GetString()??"").Equals("SHA256SUMS.txt",StringComparison.OrdinalIgnoreCase));
   if(zip.ValueKind==JsonValueKind.Undefined||sums.ValueKind==JsonValueKind.Undefined)throw new InvalidOperationException("Latest release must include Ashenfall-Windows-x64.zip and SHA256SUMS.txt.");
   string versionFile=Path.Combine(install,"version.txt");string installed=File.Exists(versionFile)?File.ReadAllText(versionFile).Trim():"";
   if(installed!=version){
    string zipPath=Path.Combine(Path.GetTempPath(),"ashenfall-update.zip"),stage=install+"_staging";
    status.Text=$"Downloading Ashenfall {version}...";
    await Download(zip.GetProperty("browser_download_url").GetString()!,zipPath);
    string sumsText=await Http.GetStringAsync(sums.GetProperty("browser_download_url").GetString()!);
    string expected=FindHash(sumsText,"Ashenfall-Windows-x64.zip");
    string actual=Convert.ToHexString(SHA256.HashData(await File.ReadAllBytesAsync(zipPath)));
    if(!CryptographicOperations.FixedTimeEquals(Convert.FromHexString(expected),Convert.FromHexString(actual)))throw new InvalidOperationException("SHA-256 verification failed.");
    status.Text="Installing update...";
    if(Directory.Exists(stage))Directory.Delete(stage,true);Directory.CreateDirectory(stage);
    ZipFile.ExtractToDirectory(zipPath,stage,true);
    string[] entries=Directory.GetFileSystemEntries(stage);string source=entries.Length==1&&Directory.Exists(entries[0])?entries[0]:stage;
    if(!File.Exists(Path.Combine(source,ExeName)))throw new FileNotFoundException("The downloaded archive does not contain Ashenfall.exe.");
    if(Directory.Exists(install))Directory.Delete(install,true);Directory.CreateDirectory(install);
    foreach(string item in Directory.GetFileSystemEntries(source)){string dest=Path.Combine(install,Path.GetFileName(item));if(Directory.Exists(item))Directory.Move(item,dest);else File.Copy(item,dest,true);}
    File.WriteAllText(Path.Combine(install,"version.txt"),version);Directory.Delete(stage,true);File.Delete(zipPath);
   }
   string game=Path.Combine(install,ExeName);if(!File.Exists(game))throw new FileNotFoundException("Ashenfall.exe was not found after installation.");
   status.Text=$"Ashenfall {version} is ready. Launching...";Process.Start(new ProcessStartInfo(game){WorkingDirectory=install,UseShellExecute=true});status.Text="Game launched.";
  }catch(Exception ex){status.Text="Update failed.";MessageBox.Show(this,ex.Message,"Ashenfall Launcher",MessageBoxButtons.OK,MessageBoxIcon.Error);}
  finally{action.Enabled=true;action.Text="Check / Play";}
 }
 async Task Download(string url,string path){
  using var response=await Http.GetAsync(url,HttpCompletionOption.ResponseHeadersRead);response.EnsureSuccessStatusCode();
  long? total=response.Content.Headers.ContentLength;await using var input=await response.Content.ReadAsStreamAsync();await using var output=File.Create(path);
  byte[] buffer=new byte[81920];long done=0;int n;
  while((n=await input.ReadAsync(buffer))>0){await output.WriteAsync(buffer.AsMemory(0,n));done+=n;if(total>0)progress.Value=Math.Clamp((int)(done*100/total.Value),0,100);status.Text=total>0?$"Downloading {done/1048576d:0.0}/{total.Value/1048576d:0.0} MB":$"Downloading {done/1048576d:0.0} MB";}
 }
 static string FindHash(string text,string filename){foreach(string line in text.Split('\n',StringSplitOptions.RemoveEmptyEntries)){var p=line.Trim().Split((char[]?)null,StringSplitOptions.RemoveEmptyEntries);if(p.Length>=2&&p[^1].TrimStart('*')==filename)return p[0];}throw new InvalidOperationException("Checksum entry is missing.");}
}