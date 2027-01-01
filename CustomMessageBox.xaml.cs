using System.Windows;

namespace ClearGlass
{
    public partial class CustomMessageBox : Window
    {
        private MessageBoxResult _result = MessageBoxResult.None;

        private CustomMessageBox()
        {
            InitializeComponent();
            MaxHeight = SystemParameters.WorkArea.Height;
            
            // Enable window dragging
            this.MouseLeftButtonDown += (s, e) =>
            {
                if (e.ChangedButton == System.Windows.Input.MouseButton.Left)
                    this.DragMove();
            };
        }

        public static MessageBoxResult Show(string message, string title = "Clear Glass",
            MessageBoxButton buttons = MessageBoxButton.OK, MessageBoxImage icon = MessageBoxImage.None,
            TextAlignment alignment = TextAlignment.Left, bool focusYes = false)
        {
            var msgBox = new CustomMessageBox();
            msgBox.Title = title;
            msgBox.MessageText.Text = message;
            msgBox.MessageText.TextAlignment = alignment;

            if (buttons is MessageBoxButton.OK or MessageBoxButton.OKCancel)
                msgBox.OkButton.Visibility = Visibility.Visible;
            if (buttons is MessageBoxButton.YesNo or MessageBoxButton.YesNoCancel)
            {
                msgBox.YesButton.Visibility = Visibility.Visible;
                msgBox.NoButton.Visibility = Visibility.Visible;
            }
            if (buttons is MessageBoxButton.OKCancel or MessageBoxButton.YesNoCancel)
                msgBox.CancelButton.Visibility = Visibility.Visible;

            msgBox.MessageIcon.Text = icon switch
            {
                MessageBoxImage.Warning => "\uE7BA",
                MessageBoxImage.Question => "\uE897",
                MessageBoxImage.Information => "\uE946",
                MessageBoxImage.Error => "\uEA39",
                _ => string.Empty
            };
            if (msgBox.MessageIcon.Text.Length == 0)
                msgBox.MessageIcon.Visibility = Visibility.Collapsed;

            // The native update prompt originally focused Yes and accepted the Y/N shortcuts.
            if (focusYes)
            {
                msgBox.Loaded += (_, _) => msgBox.YesButton.Focus();
                msgBox.YesButton.Content = new System.Windows.Controls.AccessText { Text = "_Yes" };
                msgBox.NoButton.Content = new System.Windows.Controls.AccessText { Text = "_No" };
            }

            msgBox.ShowDialog();
            return msgBox._result;
        }

        private void OnResultClick(object sender, RoutedEventArgs e)
        {
            _result = (MessageBoxResult)((FrameworkElement)sender).Tag;
            Close();
        }
    }
}
