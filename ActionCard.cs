using System.Windows;
using System.Windows.Controls;

namespace ClearGlass
{
    /// <summary>
    /// Groups an operation's heading and explanation with its existing action button.
    /// </summary>
    public sealed class ActionCard : HeaderedContentControl
    {
        public static readonly DependencyProperty DescriptionProperty =
            DependencyProperty.Register(nameof(Description), typeof(string), typeof(ActionCard),
                new PropertyMetadata(string.Empty));

        public string Description
        {
            get => (string)GetValue(DescriptionProperty);
            set => SetValue(DescriptionProperty, value);
        }
    }
}
