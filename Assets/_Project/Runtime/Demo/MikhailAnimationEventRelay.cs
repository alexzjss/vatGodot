using UnityEngine;

namespace VAT.Runtime.Demo
{
    public sealed class MikhailAnimationEventRelay : MonoBehaviour
    {
        public MikhailDemoArenaController Arena { get; set; }
        public void OnDemoAnimationEvent(string impact) => Arena?.OnDemoAnimationEvent(impact);
    }
}
