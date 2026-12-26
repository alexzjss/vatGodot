using UnityEngine;
using VAT.Core.World;

namespace VAT.Runtime.Data
{
    [CreateAssetMenu(menuName = "VAT/Region")]
    public sealed class RegionDataSO : ScriptableObject
    {
        [SerializeField] private string regionId;
        [SerializeField] private string displayName;
        [SerializeField] private Vector3 mapCenter;
        [SerializeField] private string[] campIds;
        [SerializeField] private string[] dungeonIds;

        public string RegionId => regionId;
        public string DisplayName => displayName;
        public string[] CampIds => campIds;
        public string[] DungeonIds => dungeonIds;
        public MapRegion ToMapRegion() =>
            new MapRegion(regionId, displayName, new System.Numerics.Vector3(mapCenter.x, mapCenter.y, mapCenter.z));
    }
}
