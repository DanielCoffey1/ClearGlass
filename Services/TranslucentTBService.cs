using System;
using System.Diagnostics;
using System.IO;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Threading.Tasks;

namespace ClearGlass.Services
{
    internal static class TranslucentTBService
    {
        private const string Family = "28017CharlesMilette.TranslucentTB_v826wp6bftszj";

        public static async Task ApplyAsync()
        {
            await FullRunScript.RunAsync(Path.Combine(AppContext.BaseDirectory, "Scripts", "EnsureTranslucentTB.ps1"));
            var path = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                "Packages", Family, "RoamingState", "settings.json");
            await WriteClearSettingsAsync(path);

            // Running instances watch settings.json. Launch a new one through the user's shell.
            if (IsRunning()) return;
            using var shell = Process.Start(new ProcessStartInfo
            {
                FileName = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Windows), "explorer.exe"),
                Arguments = $@"shell:AppsFolder\{Family}!TranslucentTB",
                UseShellExecute = true
            });
            for (int attempt = 0; attempt < 20; attempt++)
            {
                await Task.Delay(500);
                if (IsRunning()) return;
            }
            throw new InvalidOperationException("TranslucentTB did not start in the current session.");
        }

        private static bool IsRunning()
        {
            using var current = Process.GetCurrentProcess();
            bool running = false;
            foreach (var process in Process.GetProcessesByName("TranslucentTB"))
            {
                using (process)
                {
                    if (!process.HasExited && process.SessionId == current.SessionId)
                        running = true;
                }
            }
            return running;
        }

        internal static async Task WriteClearSettingsAsync(string path)
        {
            var previous = File.Exists(path) ? await File.ReadAllTextAsync(path) : null;
            var settings = previous == null ? new JsonObject() :
                JsonNode.Parse(previous, documentOptions: new JsonDocumentOptions
                {
                    CommentHandling = JsonCommentHandling.Skip,
                    AllowTrailingCommas = true
                }) as JsonObject ?? throw new InvalidDataException("Invalid TranslucentTB settings.");

            var desktop = (settings["desktop_appearance"] ??= new JsonObject()).AsObject();
            desktop["accent"] = "clear";
            desktop["color"] = "#00000000";
            desktop["show_line"] = false;

            // Fall back to desktop Clear in every state without deleting custom rules.
            foreach (string state in new[] { "visible_window", "maximized_window", "start_opened",
                                             "search_opened", "task_view_opened", "battery_saver" })
            {
                var appearance = (settings[state + "_appearance"] ??= new JsonObject()).AsObject();
                appearance["enabled"] = false;
            }

            var json = settings.ToJsonString(new JsonSerializerOptions { WriteIndented = true });
            if (json == previous) return;
            Directory.CreateDirectory(Path.GetDirectoryName(path) ?? throw new InvalidDataException("Missing settings folder."));
            string temp = path + "." + Guid.NewGuid().ToString("N") + ".tmp";
            try
            {
                await File.WriteAllTextAsync(temp, json);
                if (previous == null)
                    File.Move(temp, path);
                else
                {
                    var backup = path + ".before-clearglass.bak";
                    File.Replace(temp, path, File.Exists(backup) ? null : backup);
                }
            }
            finally
            {
                File.Delete(temp);
            }
        }
    }
}
