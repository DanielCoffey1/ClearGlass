namespace ClearGlass.Models
{
    public class InstalledApp : SelectableApp
    {
        public string Name { get; }
        public string Id { get; }
        public string Version { get; }

        public InstalledApp(string name, string id, string version)
        {
            Name = name;
            Id = id;
            Version = version;
        }
    }
}
