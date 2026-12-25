using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;
using VAT.Runtime.Combat;

namespace VAT.Editor
{
    public static class VatProjectBootstrap
    {
        private const string SceneFolder = "Assets/_Project/Scenes";
        private const string ShaderName = "VAT/AnimeCelLit";

        [MenuItem("VAT/Bootstrap Vertical Slice Scene")]
        private static void Bootstrap()
        {
            var shader = Shader.Find(ShaderName);
            if (shader == null)
            {
                Debug.LogError($"VAT: shader {ShaderName} não encontrado.");
                return;
            }

            if (!EditorSceneManager.SaveCurrentModifiedScenesIfUserWantsTo()) return;
            if (!AssetDatabase.IsValidFolder(SceneFolder)) AssetDatabase.CreateFolder("Assets/_Project", "Scenes");
            var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);

            var sun = new GameObject("Luz da arena").AddComponent<Light>();
            sun.type = LightType.Directional;
            sun.shadows = LightShadows.Soft;
            sun.intensity = 1.25f;
            sun.transform.rotation = Quaternion.Euler(45, -35, 0);
            RenderSettings.sun = sun;
            RenderSettings.ambientMode = AmbientMode.Flat;
            RenderSettings.ambientLight = new Color(0.55f, 0.5f, 0.58f);

            var floor = GameObject.CreatePrimitive(PrimitiveType.Plane);
            floor.name = "Chão da arena";
            floor.transform.localScale = new Vector3(4, 1, 4);
            floor.GetComponent<Renderer>().sharedMaterial = CreateMaterial(shader, "Arena Ground", new Color(0.41f, 0.37f, 0.32f));

            var player = CreateFighter("Jogador — provisório", new Vector3(0, 1, -2),
                CreateMaterial(shader, "Arena Hero", new Color(0.34f, 0.53f, 0.73f)));
            var boss = CreateFighter("Chefe — provisório", new Vector3(0, 1, 2),
                CreateMaterial(shader, "Arena Boss", new Color(0.62f, 0.27f, 0.29f)));
            boss.transform.rotation = Quaternion.Euler(0, 180, 0);

            var view = new GameObject("Câmera da arena");
            view.tag = "MainCamera";
            view.AddComponent<Camera>();
            view.AddComponent<AudioListener>();
            view.transform.SetPositionAndRotation(new Vector3(0.8f, 4, -8), Quaternion.Euler(20, 0, 0));
            view.AddComponent<ArenaCameraRig>().SetTargets(player, boss.transform);
            player.Configure(boss, view.transform, true);
            boss.Configure(player, view.transform, false);

            var path = AssetDatabase.GenerateUniqueAssetPath($"{SceneFolder}/VerticalSlice.unity");
            if (!EditorSceneManager.SaveScene(scene, path))
            {
                Debug.LogError($"VAT: não foi possível salvar a cena em {path}.");
                return;
            }
            AssetDatabase.SaveAssets();
            Selection.activeGameObject = player.gameObject;
            Debug.Log($"VAT: cena de teste criada em {path}");
        }

        private static FighterController CreateFighter(string name, Vector3 position, Material material)
        {
            var fighter = GameObject.CreatePrimitive(PrimitiveType.Capsule);
            fighter.name = name;
            fighter.transform.position = position;
            fighter.GetComponent<Renderer>().sharedMaterial = material;
            Object.DestroyImmediate(fighter.GetComponent<CapsuleCollider>());
            var body = fighter.AddComponent<CharacterController>();
            body.height = 2;
            body.radius = 0.5f;
            return fighter.AddComponent<FighterController>();
        }

        private static Material CreateMaterial(Shader shader, string name, Color color)
        {
            var path = $"{SceneFolder}/{name}.mat";
            var existing = AssetDatabase.LoadAssetAtPath<Material>(path);
            if (existing != null) return existing;
            var material = new Material(shader) { name = name };
            material.SetColor("_BaseColor", color);
            AssetDatabase.CreateAsset(material, path);
            return material;
        }
    }
}
