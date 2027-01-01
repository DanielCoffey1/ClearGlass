using System;
using System.Diagnostics;
using System.IO;
using System.Threading.Tasks;
using System.Windows;

namespace ClearGlass.Services
{
    public enum OptimizationOutcome { Success, OptionalSettingsSkipped, Failure }

    public class OptimizationService
    {
        public const string PartialFailure = @"Some changes failed. See %LOCALAPPDATA%\ClearGlass\Logs\Optimization.log for details.";

        public Task<OptimizationOutcome> OptimizeWindows(bool runDiskCleanup, bool deferSearchToTheme = false, bool neverNotify = false) =>
            RunOptimizationScript(runDiskCleanup ? "" : "-SkipDiskCleanup",
                deferSearchToTheme ? "-DeferSearchToTheme" : "",
                neverNotify ? "-NeverNotify" : "");

        public async Task RemoveOneDrive()
        {
            if (await RunOptimizationScript("-OneDriveOnly") != OptimizationOutcome.Success)
                throw new InvalidOperationException(PartialFailure);
        }

        private static async Task<OptimizationOutcome> RunOptimizationScript(params string[] options)
        {
            string script = Path.Combine(AppContext.BaseDirectory, "Scripts", "OptimizeWindows.ps1");
            if (!File.Exists(script))
                throw new FileNotFoundException("The Windows optimization script is missing.", script);

            var startInfo = new ProcessStartInfo
            {
                FileName = "powershell.exe",
                UseShellExecute = true,
                Verb = "runas",
                WindowStyle = ProcessWindowStyle.Hidden
            };
            foreach (var arg in new[] { "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-File", script })
                startInfo.ArgumentList.Add(arg);
            foreach (string option in options)
                if (option.Length > 0)
                    startInfo.ArgumentList.Add(option);

            using var process = Process.Start(startInfo)
                ?? throw new InvalidOperationException("Could not start Windows optimization.");
            await FullRunScript.WaitAsync(process, "Windows optimization");
            var outcome = ClassifyExitCode(process.ExitCode);
            if (outcome == OptimizationOutcome.Failure)
                LoggingService.Instance.LogWarning(PartialFailure);
            else if (outcome == OptimizationOutcome.OptionalSettingsSkipped)
                LoggingService.Instance.LogWarning("Windows denied optional settings. See Optimization.log for details.");
            return outcome;
        }

        internal static OptimizationOutcome ClassifyExitCode(int code) => code switch
        {
            0 => OptimizationOutcome.Success,
            2 => OptimizationOutcome.Failure,
            3 => OptimizationOutcome.OptionalSettingsSkipped,
            _ => throw new InvalidOperationException($"Windows optimization exited with code {code}.")
        };

        public async Task RemoveWindowsAIOnly()
        {
            try
            {
                await RemoveWindowsAIComponents();
            }
            catch (Exception ex)
            {
                CustomMessageBox.Show(
                    $"Error during AI component removal: {ex.Message}\n\n" +
                    "The script has attempted to restore Windows Update services automatically.\n" +
                    "If you experience issues with Windows Update, you may need to restart your computer.",
                    "AI Removal Error",
                    MessageBoxButton.OK,
                    MessageBoxImage.Error);
            }
        }

        public Task RemoveWindowsAIOnlySilent() =>
            FullRunScript.RunAsync(Path.Combine(AppContext.BaseDirectory, "Scripts", "RemoveWindowsAi.ps1"), "-Silent");

        private async Task RemoveWindowsAIComponents()
        {
            try
            {
                // Get the path to the RemoveWindowsAi.ps1 script
                string scriptPath = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "Scripts", "RemoveWindowsAi.ps1");
                
                // Check if the script exists
                if (!File.Exists(scriptPath))
                {
                    CustomMessageBox.Show(
                        "Windows AI removal script not found. Skipping AI component removal.",
                        "Warning",
                        MessageBoxButton.OK,
                        MessageBoxImage.Warning);
                    return;
                }

                // Run the AI removal script with elevated privileges
                ProcessStartInfo startInfo = new ProcessStartInfo()
                {
                    FileName = "powershell.exe",
                    Arguments = $"-NoProfile -ExecutionPolicy Bypass -File \"{scriptPath}\"",
                    UseShellExecute = true,
                    Verb = "runas",
                    CreateNoWindow = false,
                    RedirectStandardOutput = false
                };

                using var process = Process.Start(startInfo);
                if (process is null)
                {
                    throw new InvalidOperationException("Failed to start AI removal process");
                }

                await process.WaitForExitAsync();
                
                if (process.ExitCode != 0)
                {
                    CustomMessageBox.Show(
                        "Windows AI removal completed with some warnings. This is normal for systems without AI components.",
                        "AI Removal Complete",
                        MessageBoxButton.OK,
                        MessageBoxImage.Information);
                }
            }
            catch (Exception ex)
            {
                CustomMessageBox.Show(
                    $"Error during AI component removal: {ex.Message}\n\nContinuing with other optimizations...",
                    "AI Removal Warning",
                    MessageBoxButton.OK,
                    MessageBoxImage.Warning);
            }
        }

        public async Task CreateRestorePoint(bool reportFailure = false)
        {
            try
            {
                // Temporarily allow a checkpoint even if Windows created one recently.
                const string command = @"
                    $ErrorActionPreference = 'Stop'
                    $key = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'
                    $name = 'SystemRestorePointCreationFrequency'
                    $previous = Get-ItemPropertyValue -Path $key -Name $name -ErrorAction SilentlyContinue
                    try {
                        Enable-ComputerRestore -Drive 'C:\'
                        Set-ItemProperty -Path $key -Name $name -Value 0 -Type DWord -Force
                        Checkpoint-Computer -Description 'Before ClearGlass Optimization' -RestorePointType 'MODIFY_SETTINGS'
                    } finally {
                        if ($null -eq $previous) {
                            Remove-ItemProperty -Path $key -Name $name -ErrorAction SilentlyContinue
                        } else {
                            Set-ItemProperty -Path $key -Name $name -Value $previous -Type DWord -Force
                        }
                    }";
                using var restoreProcess = new Process
                {
                    StartInfo = new ProcessStartInfo
                    {
                        FileName = "powershell.exe",
                        WindowStyle = ProcessWindowStyle.Hidden,
                        Arguments = "-NoProfile -NonInteractive -EncodedCommand " + Convert.ToBase64String(System.Text.Encoding.Unicode.GetBytes(command)),
                        UseShellExecute = true,
                        Verb = "runas",
                        CreateNoWindow = true
                    }
                };
                restoreProcess.Start();
                await FullRunScript.WaitAsync(restoreProcess, "System restore point");
                if (restoreProcess.ExitCode != 0)
                    throw new InvalidOperationException("Windows could not create a restore point.");
            }
            catch (Exception ex) when (!reportFailure)
            {
                // Log the error but continue with optimization
                System.Diagnostics.Debug.WriteLine($"Error creating restore point: {ex.Message}");
            }
        }
    }
}
