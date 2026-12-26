using UnityEngine;
using UnityEngine.Timeline;

namespace VAT.Runtime.Skills
{
    public sealed class SkillTimelineMarker : Marker
    {
        [SerializeField] private string cue;
        [SerializeField] private float intensity;
        [SerializeField] private float durationSeconds;

        public string Cue => cue;
        public float Intensity => intensity;
        public float DurationSeconds => durationSeconds;

        public void Configure(string label, float strength, float duration)
        {
            name = cue = label;
            intensity = strength;
            durationSeconds = duration;
        }
    }
}
