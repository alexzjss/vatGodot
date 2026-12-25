using System;
using System.Linq;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.EventSystems;
using UnityEngine.InputSystem.UI;
using UnityEngine.UI;
using VAT.Core.UI;
using VAT.Runtime.UI;
using VAT.Runtime.VerticalSlice;
using VAT.Runtime.World;

namespace VAT.Editor
{
    public static class VatMenuCanvasBuilder
    {
        private const string Root = "Assets/_Project";
        private const int PreviewLayer = 31;

        [MenuItem("VAT/Build Menu UI Canvas")]
        private static void Build()
        {
            if (EditorApplication.isPlayingOrWillChangePlaymode) return;
            var existing = UnityEngine.Object.FindFirstObjectByType<MenuCanvasController>(FindObjectsInactive.Include);
            if (existing != null)
            {
                Selection.activeGameObject = existing.gameObject;
                Debug.Log("VAT: esta cena já contém um Canvas de menus.", existing);
                return;
            }

            Undo.IncrementCurrentGroup();
            int group = Undo.GetCurrentGroup();
            Undo.SetCurrentGroupName("Gerar Canvas de menus VAT");
            var root = new GameObject("VAT • Menus", typeof(RectTransform), typeof(Canvas), typeof(CanvasScaler), typeof(GraphicRaycaster));
            Undo.RegisterCreatedObjectUndo(root, "Canvas de menus");
            var canvas = root.GetComponent<Canvas>();
            canvas.renderMode = RenderMode.ScreenSpaceOverlay;
            canvas.sortingOrder = 50;
            var scaler = root.GetComponent<CanvasScaler>();
            scaler.uiScaleMode = CanvasScaler.ScaleMode.ScaleWithScreenSize;
            scaler.referenceResolution = new Vector2(1600, 900);
            scaler.matchWidthOrHeight = .5f;
            var safe = Stretch(root.transform, "Painéis de menu");
            var pages = Enum.GetValues(typeof(MenuScreen)).Cast<MenuScreen>()
                .Where(screen => screen != MenuScreen.Gameplay).Select(screen =>
                {
                    var panel = Stretch(safe, PageName(screen)).gameObject.AddComponent<CanvasGroup>();
                    panel.gameObject.SetActive(screen == MenuScreen.Title);
                    return new MenuCanvasController.Panel { Screen = screen, Group = panel };
                }).ToArray();

            var eventSystem = UnityEngine.Object.FindFirstObjectByType<EventSystem>(FindObjectsInactive.Include);
            if (eventSystem == null)
            {
                var events = new GameObject("VAT • Entrada da interface", typeof(EventSystem), typeof(InputSystemUIInputModule));
                Undo.RegisterCreatedObjectUndo(events, "Entrada da interface");
            }
            else
            {
                var legacy = eventSystem.GetComponent<StandaloneInputModule>();
                if (legacy != null) Undo.DestroyObjectImmediate(legacy);
                if (eventSystem.GetComponent<BaseInputModule>() == null)
                    Undo.AddComponent<InputSystemUIInputModule>(eventSystem.gameObject);
            }

            string[] keys = { "logo", "logo_mono", "trio", "shinkai", "thomas", "mikhail", "cronos", "omega", "trovao",
                "ko_shinkai", "ko_thomas", "ko_mikhail" };
            var artwork = keys.Select(id => new MenuCanvasController.Artwork { Id = id, Texture = Load<Texture2D>($"Art/Menu/{id}.png") }).ToArray();
            var controller = root.AddComponent<MenuCanvasController>();
            controller.Configure(pages, artwork, CreatePreviewStage(), Resources.GetBuiltinResource<Font>("LegacyRuntime.ttf"),
                Load<TextAsset>("Data/Seed/campaign_full.json"), Load<TextAsset>("Data/Seed/roster_seed.json"),
                UnityEngine.Object.FindFirstObjectByType<OpenWorldPlayerController>(FindObjectsInactive.Include));
            var slice = UnityEngine.Object.FindFirstObjectByType<PrologueVerticalSliceController>(FindObjectsInactive.Include);
            if (slice != null)
            {
                Undo.RecordObject(slice, "Ligar prólogo aos menus");
                slice.ConfigureMenus(controller);
                EditorUtility.SetDirty(slice);
            }

            Undo.CollapseUndoOperations(group);
            EditorSceneManager.MarkSceneDirty(root.scene);
            Selection.activeGameObject = root;
            Debug.Log("VAT: Canvas criado. Pressione Play para abrir o título; salve a cena se quiser manter o Canvas.", root);
        }

        private static MenuPreviewStage CreatePreviewStage()
        {
            var studio = new GameObject("VAT • Vitrine 3D");
            Undo.RegisterCreatedObjectUndo(studio, "Vitrine de personagens");
            studio.transform.position = new Vector3(0, -200, 0);
            var stage = studio.AddComponent<MenuPreviewStage>();
            var view = new GameObject("Câmera da vitrine");
            view.transform.SetParent(studio.transform, false);
            view.transform.localPosition = new Vector3(0, .9f, -4);
            var camera = view.AddComponent<Camera>();
            camera.clearFlags = CameraClearFlags.SolidColor;
            camera.backgroundColor = Color.clear;
            camera.orthographic = true;
            camera.orthographicSize = 1.07f;
            camera.nearClipPlane = .01f;
            camera.farClipPlane = 9;
            camera.cullingMask = 1 << PreviewLayer;
            camera.allowHDR = false;
            camera.allowMSAA = false;
            camera.enabled = false;

            var key = CreateLight(studio.transform, "Luz principal", new Color(1f, .90f, .77f), 2.2f,
                new Vector3(.6f, 2.25f, -1.85f));
            key.type = LightType.Directional;
            key.transform.rotation = Quaternion.Euler(41, -29, 0);
            var rim = CreateLight(studio.transform, "Contraluz", new Color(.61f, .74f, 1f), 2.8f,
                new Vector3(-.5f, 1.75f, 1.30f));
            var models = MenuCatalog.Heroes.Select(hero =>
            {
                var name = char.ToUpperInvariant(hero.Id[0]) + hero.Id.Substring(1);
                return MakeActor(studio.transform, hero.Id, Load<GameObject>($"Art/Models/{name}.fbx"), 1.80f, Vector3.zero);
            }).Where(actor => actor != null).ToArray();
            var weapons = new[]
            {
                MakeActor(studio.transform, "denkirehai", Load<GameObject>("Art/Models/Weapon_ShinkaiKatana.fbx"), .9f, new Vector3(.51f, .58f, -.26f)),
                MakeActor(studio.transform, "kazerehai", Load<GameObject>("Art/Models/Weapon_MikhailKatana.fbx"), .9f, new Vector3(.51f, .58f, -.26f))
            }.Where(actor => actor != null).ToArray();
            stage.Configure(camera, models, weapons, key, rim, Shader.Find("VAT/AnimeCelLit"));
            return stage;
        }

        private static Light CreateLight(Transform parent, string name, Color color, float intensity, Vector3 position)
        {
            var source = new GameObject(name);
            source.transform.SetParent(parent, false);
            source.transform.localPosition = position;
            var light = source.AddComponent<Light>();
            light.type = LightType.Point;
            light.color = color;
            light.intensity = intensity;
            light.range = 5;
            light.cullingMask = 1 << PreviewLayer;
            light.enabled = false;
            return light;
        }

        private static MenuPreviewStage.Actor MakeActor(Transform parent, string id, GameObject prefab, float height, Vector3 origin)
        {
            if (prefab == null) return null;
            var pivot = new GameObject(id);
            pivot.transform.SetParent(parent, false);
            var model = (GameObject)PrefabUtility.InstantiatePrefab(prefab, pivot.transform);
            foreach (var child in model.GetComponentsInChildren<Transform>(true)) child.gameObject.layer = PreviewLayer;
            var parts = model.GetComponentsInChildren<Renderer>(true);
            if (parts.Length == 0)
            {
                UnityEngine.Object.DestroyImmediate(pivot);
                return null;
            }
            var bounds = parts[0].bounds;
            foreach (var part in parts.Skip(1)) bounds.Encapsulate(part.bounds);
            float scale = height / ((origin == Vector3.zero) ? Mathf.Max(.01f, bounds.size.y) :
                Mathf.Max(.01f, bounds.size.x, bounds.size.y, bounds.size.z));
            var center = new Vector3(bounds.center.x, origin == Vector3.zero ? bounds.min.y : bounds.center.y, bounds.center.z);
            model.transform.localScale *= scale;
            model.transform.localPosition = -(center - pivot.transform.position) * scale;
            pivot.transform.localPosition = origin;
            pivot.SetActive(false);
            return new MenuPreviewStage.Actor { Id = id, Model = pivot };
        }

        private static RectTransform Stretch(Transform parent, string name)
        {
            var node = new GameObject(name, typeof(RectTransform)).GetComponent<RectTransform>();
            node.SetParent(parent, false);
            node.anchorMin = Vector2.zero;
            node.anchorMax = Vector2.one;
            node.offsetMin = node.offsetMax = Vector2.zero;
            return node;
        }

        private static T Load<T>(string path) where T : UnityEngine.Object => AssetDatabase.LoadAssetAtPath<T>($"{Root}/{path}");

        private static string PageName(MenuScreen screen) => screen switch
        {
            MenuScreen.Title => "Título", MenuScreen.MainMenu => "Menu principal", MenuScreen.Story => "História",
            MenuScreen.CharacterSelect => "Seleção de personagens", MenuScreen.CharacterSheet => "Ficha do personagem",
            MenuScreen.Camp => "Acampamento e ferraria", MenuScreen.Loading => "Carregamento", MenuScreen.GameOver => "Derrota",
            MenuScreen.Pause => "Pausa", MenuScreen.Controls => "Controles", MenuScreen.Options => "Opções", _ => "O fim"
        };
    }
}
