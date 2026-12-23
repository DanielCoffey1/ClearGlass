using System;
using System.Diagnostics;
using System.IO;
using System.Text.RegularExpressions;

namespace ClearGlass.Services
{
    internal static class SelfUninstallService
    {
        internal static bool ShouldUninstall(bool requested, int completed, int expected, int failures) =>
            requested && expected > 0 && completed == expected && failures == 0;

        internal static string? FindUninstaller()
        {
            var registered = Microsoft.Win32.Registry.GetValue(
                @"HKEY_LOCAL_MACHINE\Software\ClearGlass", "Uninstaller", null) as string;
            return ValidatePath(registered, Environment.ProcessPath, AppContext.BaseDirectory);
        }

        internal static string? ValidatePath(string? registered, string? executable, string directory)
        {
            if (registered == null || !Path.IsPathFullyQualified(registered) ||
                !string.Equals(executable, Path.Combine(directory, "ClearGlass.exe"), StringComparison.OrdinalIgnoreCase))
                return null;

            var name = Path.GetFileName(registered);
            if (!Regex.IsMatch(name, @"\Aunins[0-9]{3}\.exe\z", RegexOptions.IgnoreCase) ||
                !string.Equals(registered, Path.Combine(directory, name), StringComparison.OrdinalIgnoreCase) ||
                !File.Exists(registered) || !File.Exists(Path.ChangeExtension(registered, ".dat")))
                return null;
            return registered;
        }

        internal static void Start()
        {
            var path = FindUninstaller() ?? throw new InvalidOperationException("ClearGlass uninstaller unavailable.");
            var start = new ProcessStartInfo
            {
                FileName = path,
                UseShellExecute = false,
                WorkingDirectory = Environment.SystemDirectory,
                Arguments = $"/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /LOG /ClearGlassPid={Environment.ProcessId}"
            };
            using var process = Process.Start(start) ?? throw new InvalidOperationException("Could not start the uninstaller.");
        }
    }
}
