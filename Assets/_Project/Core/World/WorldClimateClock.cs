using System;
using System.Collections.Generic;
using System.Numerics;
using System.Runtime.Serialization;

namespace VAT.Core.World
{
    [DataContract]
    public sealed class WorldTimePhase
    {
        [DataMember(Name = "id", IsRequired = true)] public string Id { get; private set; }
        [DataMember(Name = "hour", IsRequired = true)] public float Hour { get; private set; }
        internal void Validate(WorldPhase phase)
        {
            WorldValidation.Finite(Hour);
            WorldValidation.Check(string.Equals(Id, phase.ToString(), StringComparison.OrdinalIgnoreCase) &&
                Hour >= 0 && Hour < 24, "Invalid time phase.");
        }
    }

    [DataContract]
    public sealed class WorldClimate
    {
        [DataMember(Name = "id", IsRequired = true)] public string Id { get; private set; }
        [DataMember(Name = "samples", IsRequired = true)] private WorldClimateSample[] samples { get; set; }
        [DataMember(Name = "weather", IsRequired = true)] private string[] weather { get; set; }
        public IReadOnlyList<WorldClimateSample> Samples => WorldValidation.View(samples);
        public IReadOnlyList<string> Weather => WorldValidation.View(weather);
        internal void Validate()
        {
            WorldValidation.Check(WorldValidation.Items(samples).Count == 4 && Weather.Count > 0, "Invalid climate profile.");
            foreach (var sample in samples) sample.Validate();
            foreach (var item in weather) WorldValidation.Required(item);
        }
        internal WorldClimateSample Sample(int i) => samples[i];
        internal string WeatherAt(double period) => weather[(int)(period % weather.Length)];
    }

    [DataContract]
    public sealed class WorldClimateSample
    {
        [DataMember(Name = "sunColor", IsRequired = true)] public WorldPoint SunColor { get; private set; }
        [DataMember(Name = "sunIntensity", IsRequired = true)] public float SunIntensity { get; private set; }
        [DataMember(Name = "fogColor", IsRequired = true)] public WorldPoint FogColor { get; private set; }
        [DataMember(Name = "fogDensity", IsRequired = true)] public float FogDensity { get; private set; }
        [DataMember(Name = "ambient", IsRequired = true)] public WorldPoint Ambient { get; private set; }
        [DataMember(Name = "particles", IsRequired = true)] public string Particles { get; private set; }
        [DataMember(Name = "wind", IsRequired = true)] public float Wind { get; private set; }
        internal void Validate()
        {
            WorldValidation.Point(SunColor); WorldValidation.Point(FogColor); WorldValidation.Point(Ambient);
            WorldValidation.Nonnegative(SunIntensity); WorldValidation.Nonnegative(FogDensity);
            WorldValidation.Required(Particles); WorldValidation.Nonnegative(Wind);
        }
    }

    public readonly struct WorldAtmosphere
    {
        public WorldAtmosphere(Vector3 sunColor, float sunIntensity, Vector3 fogColor, float fogDensity,
            Vector3 ambient, string particles, float wind, string weather, float precipitation)
        {
            SunColor = sunColor; SunIntensity = sunIntensity; FogColor = fogColor; FogDensity = fogDensity;
            Ambient = ambient; Particles = particles; Wind = wind; Weather = weather; Precipitation = precipitation;
        }
        public Vector3 SunColor { get; }
        public float SunIntensity { get; }
        public Vector3 FogColor { get; }
        public float FogDensity { get; }
        public Vector3 Ambient { get; }
        public string Particles { get; }
        public float Wind { get; }
        public string Weather { get; }
        public float Precipitation { get; }
        internal static WorldAtmosphere Blend(WorldAtmosphere a, WorldAtmosphere b, float t) => new WorldAtmosphere(
            Vector3.Lerp(a.SunColor, b.SunColor, t), WorldValidation.Lerp(a.SunIntensity, b.SunIntensity, t),
            Vector3.Lerp(a.FogColor, b.FogColor, t), WorldValidation.Lerp(a.FogDensity, b.FogDensity, t),
            Vector3.Lerp(a.Ambient, b.Ambient, t), t < .5f ? a.Particles : b.Particles,
            WorldValidation.Lerp(a.Wind, b.Wind, t), t < .5f ? a.Weather : b.Weather,
            WorldValidation.Lerp(a.Precipitation, b.Precipitation, t));
    }

    public sealed class WorldClimateClock
    {
        private readonly WorldDatabase world;
        private readonly float hoursPerSecond;
        private readonly float transitionSeconds;
        private double elapsedHours;
        private WorldClimate target;
        private WorldAtmosphere previous;
        private float blend = 1;
        public float Hour => (float)(elapsedHours % 24);
        public WorldPhase Phase { get; private set; }
        public WorldAtmosphere Atmosphere { get; private set; }
        public string ClimateId => target.Id;

        public WorldClimateClock(WorldDatabase world, float startHour = 8, float hoursPerSecond = .02f, float transitionSeconds = 5)
        {
            this.world = world ?? throw new ArgumentNullException(nameof(world));
            RequireNonnegative(startHour); RequireNonnegative(hoursPerSecond); RequireNonnegative(transitionSeconds);
            this.hoursPerSecond = hoursPerSecond; this.transitionSeconds = transitionSeconds;
            elapsedHours = startHour; target = world.Climates["default"];
            Atmosphere = Evaluate();
        }

        public void Advance(float seconds, string regionId = null)
        {
            RequireNonnegative(seconds);
            var region = regionId != null && world.Regions.TryGetValue(regionId, out var value) ? value : null;
            var next = world.Climates[region?.ClimateId ?? "default"];
            if (target != next) { previous = Atmosphere; target = next; blend = 0; }
            elapsedHours += (double)seconds * hoursPerSecond;
            blend = transitionSeconds == 0 ? 1 : Math.Min(1, blend + seconds / transitionSeconds);
            var now = Evaluate();
            Atmosphere = blend >= 1 ? now : WorldAtmosphere.Blend(previous, now, blend);
        }

        private WorldAtmosphere Evaluate()
        {
            var hour = Hour;
            var a = 3;
            for (var i = 0; i < 4; i++) if (hour >= world.Phases[i].Hour) a = i;
            var b = (a + 1) % 4;
            var from = world.Phases[a].Hour;
            var to = world.Phases[b].Hour + (b == 0 ? 24 : 0);
            if (hour < from) hour += 24;
            var t = (hour - from) / (to - from);
            t = t * t * (3 - 2 * t);
            Phase = (WorldPhase)(t < .5f ? a : b);
            var period = Math.Floor(elapsedHours / 4);
            var weather = target.WeatherAt(period);
            return WorldAtmosphere.Blend(At(target.Sample(a), weather), At(target.Sample(b), weather), t);
        }

        private static WorldAtmosphere At(WorldClimateSample s, string weather)
        {
            var precipitation = weather == "storm" || weather == "blizzard" ? 1 : weather == "rain" ? .55f : 0;
            return new WorldAtmosphere(s.SunColor.Position, s.SunIntensity * (1 - .45f * precipitation), s.FogColor.Position,
                s.FogDensity + (weather == "fog" ? .012f : .003f * precipitation), s.Ambient.Position,
                s.Particles, s.Wind + precipitation, weather, precipitation);
        }

        private static void RequireNonnegative(float value)
        {
            if (value < 0 || float.IsNaN(value) || float.IsInfinity(value)) throw new ArgumentOutOfRangeException(nameof(value));
        }
    }
}
