namespace ClearGlass.Models
{
    public class WindowsApp : SelectableApp
    {
        private string _name = string.Empty;
        private string _displayName = string.Empty;
        private string _packageFullName = string.Empty;

        public string Name
        {
            get => _name;
            set
            {
                _name = value;
                OnPropertyChanged();
            }
        }

        public string DisplayName
        {
            get => _displayName;
            set
            {
                _displayName = value;
                OnPropertyChanged();
            }
        }

        public string PackageFullName
        {
            get => _packageFullName;
            set
            {
                _packageFullName = value;
                OnPropertyChanged();
            }
        }
    }
}
