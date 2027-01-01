namespace ClearGlass.Services.Models
{
    /// <summary>
    /// Represents progress information during theme application
    /// </summary>
    public class ThemeApplicationProgress
    {
        /// <summary>
        /// Gets the current step description
        /// </summary>
        public string Step { get; }

        /// <summary>
        /// Gets the percentage complete (0-100)
        /// </summary>
        public int PercentComplete { get; }

        public ThemeApplicationProgress(string step, int percentComplete)
        {
            Step = step;
            PercentComplete = percentComplete;
        }
    }
}
