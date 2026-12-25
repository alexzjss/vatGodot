using UnityEngine;
using UnityEngine.Rendering;

namespace VAT.Runtime.World
{
    [DisallowMultipleComponent]
    public sealed class WorldAtmosphereController : MonoBehaviour
    {
        [SerializeField] private WorldStreamingManager world;
        [SerializeField] private Light sun;
        [SerializeField] private ParticleSystem airborne;
        [SerializeField] private ParticleSystem rain;
        [SerializeField] private ParticleSystem snow;
        [SerializeField] private WindZone wind;

        public void Configure(WorldStreamingManager manager, Light directionalLight)
        {
            world = manager; sun = directionalLight;
        }

        private void LateUpdate()
        {
            var clock = world ? world.Clock : null;
            if (clock == null) return;
            var air = clock.Atmosphere;
            if (sun)
            {
                sun.transform.rotation = Quaternion.Euler(Mathf.Lerp(-15, 65, Mathf.Max(0, Mathf.Sin((clock.Hour - 6) / 24 * Mathf.PI * 2))),
                    65 + clock.Hour * 10, 0);
                sun.intensity = air.SunIntensity;
                sun.color = ColorOf(air.SunColor);
            }
            RenderSettings.ambientMode = AmbientMode.Flat;
            RenderSettings.ambientLight = ColorOf(air.Ambient);
            RenderSettings.fog = true;
            RenderSettings.fogMode = FogMode.Exponential;
            RenderSettings.fogColor = ColorOf(air.FogColor);
            RenderSettings.fogDensity = air.FogDensity;
            if (wind) wind.windMain = air.Wind;
            if (airborne)
            {
                var main = airborne.main;
                main.startColor = air.Particles == "ember" ? new Color(1, .46f, .16f) :
                    air.Particles == "frost" || air.Particles == "spray" ? new Color(.68f, .83f, .95f) :
                    new Color(.89f, .78f, .54f);
            }
            var frozen = air.Weather == "blizzard" || air.Particles == "frost";
            SetRate(rain, frozen ? 0 : air.Precipitation * 350);
            SetRate(snow, frozen ? air.Precipitation * 130 : 0);
        }

        private static void SetRate(ParticleSystem particles, float rate)
        {
            if (!particles) return;
            var emission = particles.emission;
            emission.rateOverTime = rate;
        }

        private static Color ColorOf(System.Numerics.Vector3 value) => new Color(value.X, value.Y, value.Z);
    }
}
