using System;
using System.Collections.Generic;
using UnityEditor;

namespace VAT.Editor
{
    /// <summary>Configura os clipes do esqueleto mestre: nome, loop e animação no lugar.</summary>
    public sealed class VatAnimationImporter : AssetPostprocessor
    {
        private const string Folder = "Assets/_Project/Art/Animations/Humanoid/";

        private static readonly HashSet<string> Looping = new HashSet<string>(StringComparer.Ordinal)
        {
            "Idle", "Idle_Breathing", "Combat_Idle", "Walk", "Run", "Ninja_Run"
        };

        private void OnPreprocessAnimation()
        {
            var separator = assetPath.IndexOf('@');
            if (separator < 0 || !assetPath.StartsWith(Folder, StringComparison.Ordinal)) return;

            var name = System.IO.Path.GetFileNameWithoutExtension(assetPath.Substring(separator + 1));
            var importer = (ModelImporter)assetImporter;
            if (importer.clipAnimations.Length > 0) return;

            var clips = importer.defaultClipAnimations;
            foreach (var clip in clips)
            {
                clip.name = name;
                clip.loopTime = Looping.Contains(name);
                clip.lockRootRotation = true;
                clip.lockRootHeightY = true;
                clip.lockRootPositionXZ = true;
                clip.keepOriginalOrientation = true;
                clip.keepOriginalPositionY = true;
                clip.keepOriginalPositionXZ = true;
            }
            importer.clipAnimations = clips;
        }
    }
}
