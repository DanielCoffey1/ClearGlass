using System;
using System.Diagnostics;
using System.Threading.Tasks;
using System.Text.RegularExpressions;
using System.Collections.Generic;
using ClearGlass.Models;
using System.Text;
using System.Linq;

namespace ClearGlass.Services
{
    public class WingetService
    {
        private static Process CreateProcess(string arguments, Encoding? encoding = null) => new()
        {
            StartInfo = new ProcessStartInfo
            {
                FileName = "winget",
                Arguments = arguments,
                UseShellExecute = false,
                RedirectStandardOutput = true,
                RedirectStandardError = true,
                CreateNoWindow = true,
                StandardOutputEncoding = encoding
            }
        };

        private static Task WaitForExitIgnoringOutput(Process process) =>
            Task.WhenAll(process.StandardOutput.BaseStream.CopyToAsync(System.IO.Stream.Null),
                process.StandardError.BaseStream.CopyToAsync(System.IO.Stream.Null), process.WaitForExitAsync());

        private static async Task<string> RunWithOutput(Process process)
        {
            var output = new StringBuilder();
            void Capture(object sender, DataReceivedEventArgs e)
            {
                if (e.Data == null) return;
                lock (output)
                {
                    output.Append(e.Data).Append('\n');
                    Console.WriteLine(e.Data);
                }
            }

            process.OutputDataReceived += Capture;
            process.ErrorDataReceived += Capture;
            process.Start();
            process.BeginOutputReadLine();
            process.BeginErrorReadLine();
            await process.WaitForExitAsync();
            return output.ToString();
        }

        public async Task<bool> IsWingetInstalled()
        {
            try
            {
                using var process = CreateProcess("--version");

                process.Start();
                var errors = process.StandardError.BaseStream.CopyToAsync(System.IO.Stream.Null);
                string version = await process.StandardOutput.ReadToEndAsync();
                await errors;
                await process.WaitForExitAsync();
                
                if (process.ExitCode == 0)
                {
                    Console.WriteLine($"Found winget version: {version.Trim()}");
                    return true;
                }
                return false;
            }
            catch
            {
                Console.WriteLine("Winget is not installed.");
                return false;
            }
        }

        public async Task InstallWinget()
        {
            Console.WriteLine("Opening Microsoft Store to install winget (App Installer)...");
            // Open the Microsoft Store page for App Installer (which includes winget)
            await Task.Run(() => Process.Start(new ProcessStartInfo
            {
                FileName = "ms-windows-store://pdp/?ProductId=9NBLGGH4NNS1",
                UseShellExecute = true
            }));

            throw new Exception(
                "Please install the App Installer from the Microsoft Store that just opened.\n" +
                "After installation is complete, restart Clear Glass to continue.");
        }

        public async Task<bool> IsAppInstalled(string packageId, string? source = null)
        {
            var sourceArg = string.IsNullOrEmpty(source) ? "" : $"--source {source}";
            using var process = CreateProcess($"list --id {packageId} --exact {sourceArg} --accept-source-agreements");

            process.Start();
            await WaitForExitIgnoringOutput(process);
            return process.ExitCode == 0;
        }

        public async Task UpdateApp(string packageId, string appName, string? source = null)
        {
            Console.WriteLine($"Checking for {appName} updates...");

            var sourceArg = string.IsNullOrEmpty(source) ? "" : $"--source {source}";
            using var process = CreateProcess($"upgrade --id {packageId} --exact {sourceArg} --accept-source-agreements --accept-package-agreements");

            var output = await RunWithOutput(process);

            // Exit code -1978335189 means no updates available
            if (process.ExitCode != 0 && process.ExitCode != -1978335189)
            {
                throw new Exception($"Failed to update {appName}. Error:\n{output}");
            }
        }

        public async Task InstallApp(string packageId, string appName, string? source = null)
        {
            if (!await IsWingetInstalled())
            {
                await InstallWinget();
                return;
            }

            // Check if app is already installed
            if (await IsAppInstalled(packageId, source))
            {
                Console.WriteLine($"{appName} is already installed. Checking for updates...");
                await UpdateApp(packageId, appName, source);
                return;
            }

            Console.WriteLine($"Installing {appName}...");
            var sourceArg = string.IsNullOrEmpty(source) ? "" : $"--source {source}";
            using var process = CreateProcess($"install --id {packageId} --exact {sourceArg} --accept-source-agreements --accept-package-agreements");

            var output = await RunWithOutput(process);

            if (process.ExitCode != 0)
            {
                throw new Exception($"Failed to install {appName}. Error:\n{output}");
            }
            
            Console.WriteLine($"{appName} has been successfully installed!");
        }

        public async Task<List<InstalledApp>> GetInstalledApps() =>
            (await ListApps("list --accept-source-agreements")).OrderBy(app => app.Name).ToList();

        private async Task<InstalledApp?> GetAppInfo(string packageId) =>
            (await ListApps($"list --id {packageId} --exact --accept-source-agreements")).FirstOrDefault();

        private async Task<IEnumerable<InstalledApp>> ListApps(string arguments)
        {
            if (!await IsWingetInstalled()) return Array.Empty<InstalledApp>();

            using var process = CreateProcess(arguments, Encoding.UTF8);
            process.Start();
            var errors = process.StandardError.ReadToEndAsync();
            string output = await process.StandardOutput.ReadToEndAsync();
            await process.WaitForExitAsync();
            await errors;
            return process.ExitCode == 0 ? ParseApps(output) : Array.Empty<InstalledApp>();
        }

        private static IEnumerable<InstalledApp> ParseApps(string output)
        {
            using var reader = new System.IO.StringReader(output);
            bool headerPassed = false;
            while (reader.ReadLine() is string line)
            {
                if (!headerPassed)
                {
                    headerPassed = line.Contains("Name") && line.Contains("Id") && line.Contains("Version");
                    continue;
                }

                if (string.IsNullOrWhiteSpace(line) || line.StartsWith("--")) continue;
                var parts = Regex.Split(line.Trim(), @"\s{2,}");
                if (parts.Length >= 3)
                    yield return new InstalledApp(parts[0].Trim(), parts[1].Trim(), parts[2].Trim());
            }
        }

        public async Task UninstallApp(string packageId)
        {
            if (!await IsWingetInstalled())
            {
                throw new Exception("Winget is not installed on this system.");
            }

            var appInfo = await GetAppInfo(packageId);
            string appName = appInfo?.Name ?? packageId;

            using var process = CreateProcess($"uninstall --id {packageId} --silent --accept-source-agreements");

            try
            {
                process.Start();
                await WaitForExitIgnoringOutput(process);

                if (process.ExitCode != 0)
                {
                    throw new Exception($"Winget uninstall failed with exit code: {process.ExitCode}");
                }

                // After successful winget uninstall, perform thorough cleanup
                var uninstallService = new UninstallService(this);
                var progress = new Progress<string>(message => Debug.WriteLine($"Cleanup: {message}"));
                await uninstallService.CleanupAfterUninstall(packageId, appName, progress);
            }
            catch (Exception ex)
            {
                throw new Exception($"Error uninstalling app: {ex.Message}", ex);
            }
        }
    }
}
