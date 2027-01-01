using System.Windows;

namespace ClearGlass
{
    public enum BrowserChoice
    {
        Both,
        LibreWolf,
        Brave,
        Cancel
    }

    public partial class BrowserChoiceDialog : Window
    {
        public BrowserChoice Choice { get; private set; }

        public BrowserChoiceDialog()
        {
            InitializeComponent();
            Choice = BrowserChoice.Cancel;
        }

        private void OnChoiceClick(object sender, RoutedEventArgs e)
        {
            Choice = (BrowserChoice)((FrameworkElement)sender).Tag;
            DialogResult = true;
        }
    }
}
