using System;
using System.Diagnostics;
using System.IO;
using System.Threading;
using System.Threading.Tasks;

namespace ClearGlass.Services
{
    // The full run inherits the app's administrator token. Never request elevation mid-run.
    internal static class FullRunScript
    {
        public static async Task RunAsync(string path, params string[] switches)
        {
            if (!File.Exists(path))
                throw new FileNotFoundException("Missing ClearGlass script", path);

            var start = new ProcessStartInfo
            {
                FileName = Path.Combine(Environment.SystemDirectory, "WindowsPowerShell", "v1.0", "powershell.exe"),
                UseShellExecute = false,
                CreateNoWindow = true
            };
            foreach (string arg in new[] { "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-File", path })
                start.ArgumentList.Add(arg);
            foreach (string option in switches)
                start.ArgumentList.Add(option);

            using var process = Process.Start(start) ?? throw new InvalidOperationException("Cannot start PowerShell.");
            await WaitAsync(process, Path.GetFileName(path));
            if (process.ExitCode != 0)
                throw new InvalidOperationException($"{Path.GetFileName(path)} exited with code {process.ExitCode}.");
        }

        internal static async Task WaitAsync(Process process, string step)
        {
            using var timeout = new CancellationTokenSource(TimeSpan.FromMinutes(30));
            try
            {
                await process.WaitForExitAsync(timeout.Token);
            }
            catch (OperationCanceledException) when (timeout.IsCancellationRequested)
            {
                // Never kill a servicing process or start another change on top of it.
                throw new TimeoutException($"{step} is still running. Remaining steps were stopped.");
            }
        }
    }
}
