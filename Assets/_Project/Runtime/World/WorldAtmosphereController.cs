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
        [SerializeField] private Material skyMaterial;
        private Material previousSky;
        private Material sky;

        public void Configure(WorldStreamingManager manager, Light directionalLight)
        {
            world = manager; sun = directionalLight;
        }

        public void SetSkyMaterial(Material material) => skyMaterial = material;

        private void OnEnable()
        {
            if (!skyMaterial) return;
            previousSky = RenderSettings.skybox;
            sky = new Material(skyMaterial);
            RenderSettings.skybox = sky;
        }

        private void OnDisable()
        {
            if (!sky) return;
            if (RenderSettings.skybox == sky) RenderSettings.skybox = previousSky;
            Destroy(sky);
            sky = null;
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
            var ambient = ColorOf(air.Ambient);
            var horizon = ColorOf(air.FogColor);
            var day = Mathf.Clamp01(air.SunIntensity);
            var zenith = Color.Lerp(new Color(.026f, .064f, .14f), new Color(.13f, .37f, .66f), day);
            RenderSettings.ambientMode = AmbientMode.Trilight;
            RenderSettings.ambientSkyColor = Color.Lerp(ambient, zenith, .25f);
            RenderSettings.ambientEquatorColor = ambient;
            RenderSettings.ambientGroundColor = ambient * .54f;
            RenderSettings.fog = true;
            RenderSettings.fogMode = FogMode.Exponential;
            RenderSettings.fogColor = horizon;
            RenderSettings.fogDensity = air.FogDensity * Mathf.Lerp(.08f, .8f, air.Precipitation);
            if (sky)
            {
                sky.SetColor("_Horizon", horizon);
                sky.SetColor("_Zenith", zenith);
                sky.SetColor("_Cloud", Color.Lerp(horizon * .62f, new Color(.87f, .92f, .94f), day));
                sky.SetColor("_SunTint", ColorOf(air.SunColor) * day);
                var direction = sun ? -sun.transform.forward : Vector3.up;
                sky.SetVector("_SunDirection", new Vector4(direction.x, direction.y, direction.z, 0));
            }
            Shader.SetGlobalFloat("_VATWorldWind", air.Wind);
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
