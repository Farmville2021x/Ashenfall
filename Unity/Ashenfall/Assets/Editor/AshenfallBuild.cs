using System.IO;
using UnityEditor;
using UnityEditor.Build.Reporting;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.SceneManagement;

namespace Ashenfall.Editor
{
    public static class AshenfallBuild
    {
        private const string ScenePath = "Assets/Scenes/AshenfallPrototype.unity";
        private const string LootPrefabPath = "Assets/Ashenfall/Prefabs/GoldPickup.prefab";

        public static void BuildWindows()
        {
            CreatePrototypeScene();
            Directory.CreateDirectory("build/StandaloneWindows64");
            var options = new BuildPlayerOptions
            {
                scenes = new[] { ScenePath },
                locationPathName = "build/StandaloneWindows64/Ashenfall.exe",
                target = BuildTarget.StandaloneWindows64,
                options = BuildOptions.None
            };
            BuildReport report = BuildPipeline.BuildPlayer(options);
            if (report.summary.result != BuildResult.Succeeded)
                throw new System.Exception($"Ashenfall Windows build failed: {report.summary.result}");
            Debug.Log($"Ashenfall build complete: {report.summary.outputPath}");
        }

        [MenuItem("Ashenfall/Create Prototype Scene")]
        public static void CreatePrototypeScene()
        {
            Directory.CreateDirectory("Assets/Scenes");
            Directory.CreateDirectory("Assets/Ashenfall/Prefabs");
            CreateLootPrefab();

            var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
            RenderSettings.ambientLight = new Color(0.28f, 0.30f, 0.36f);
            RenderSettings.fog = true;
            RenderSettings.fogColor = new Color(0.12f, 0.14f, 0.19f);
            RenderSettings.fogDensity = 0.012f;

            var ground = GameObject.CreatePrimitive(PrimitiveType.Plane);
            ground.name = "Ruined Courtyard Ground";
            ground.transform.localScale = new Vector3(8, 1, 8);
            ground.GetComponent<Renderer>().sharedMaterial = MakeMaterial(new Color(0.19f, 0.20f, 0.22f));

            var directional = new GameObject("Moonlight");
            var light = directional.AddComponent<Light>();
            light.type = LightType.Directional;
            light.intensity = 0.8f;
            directional.transform.rotation = Quaternion.Euler(45, -30, 0);

            var player = GameObject.CreatePrimitive(PrimitiveType.Capsule);
            player.name = "Player";
            player.transform.position = new Vector3(0, 1, 0);
            player.GetComponent<Renderer>().sharedMaterial = MakeMaterial(new Color(0.18f, 0.34f, 0.52f));
            Object.DestroyImmediate(player.GetComponent<CapsuleCollider>());
            player.AddComponent<CharacterController>();
            player.AddComponent<PlayerController>();
            player.AddComponent<PlayerCombat>();
            player.AddComponent<PlayerStats>();
            player.AddComponent<LootWallet>();
            player.AddComponent<Health>();

            var cameraObject = new GameObject("Main Camera");
            cameraObject.tag = "MainCamera";
            var camera = cameraObject.AddComponent<Camera>();
            camera.fieldOfView = 50;
            cameraObject.AddComponent<AudioListener>();
            var cameraRig = cameraObject.AddComponent<IsometricCamera>();
            SetObjectReference(cameraRig, "target", player.transform);
            cameraObject.transform.position = new Vector3(0, 13, -9);
            cameraObject.transform.rotation = Quaternion.Euler(55, 0, 0);

            var enemy = GameObject.CreatePrimitive(PrimitiveType.Capsule);
            enemy.name = "Ashen Raider";
            enemy.transform.position = new Vector3(3, 1, 3);
            enemy.GetComponent<Renderer>().sharedMaterial = MakeMaterial(new Color(0.48f, 0.16f, 0.12f));
            var enemyHealth = enemy.AddComponent<Health>();
            enemyHealth.SetMaxHealth(60, true);
            var ai = enemy.AddComponent<EnemyAI>();
            SetObjectReference(ai, "target", player.transform);
            SetObjectReference(ai, "lootPrefab", AssetDatabase.LoadAssetAtPath<GameObject>(LootPrefabPath));

            var hudObject = new GameObject("HUD");
            var hud = hudObject.AddComponent<SimpleHUD>();
            SetObjectReference(hud, "stats", player.GetComponent<PlayerStats>());
            SetObjectReference(hud, "health", player.GetComponent<Health>());
            SetObjectReference(hud, "wallet", player.GetComponent<LootWallet>());

            EditorSceneManager.SaveScene(scene, ScenePath);
            AssetDatabase.SaveAssets();
            AssetDatabase.Refresh();
        }

        private static void CreateLootPrefab()
        {
            var existing = AssetDatabase.LoadAssetAtPath<GameObject>(LootPrefabPath);
            if (existing != null) return;
            var loot = GameObject.CreatePrimitive(PrimitiveType.Sphere);
            loot.name = "Gold Pickup";
            loot.transform.localScale = Vector3.one * 0.45f;
            loot.GetComponent<Renderer>().sharedMaterial = MakeMaterial(new Color(0.95f, 0.62f, 0.08f), 0.7f);
            var pickup = loot.AddComponent<LootPickup>();
            var collider = loot.GetComponent<SphereCollider>();
            collider.isTrigger = true;
            PrefabUtility.SaveAsPrefabAsset(loot, LootPrefabPath);
            Object.DestroyImmediate(loot);
        }

        private static Material MakeMaterial(Color color, float metallic = 0.1f)
        {
            var shader = Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard");
            var material = new Material(shader) { color = color };
            if (material.HasProperty("_Metallic")) material.SetFloat("_Metallic", metallic);
            return material;
        }

        private static void SetObjectReference(Object target, string property, Object value)
        {
            var serialized = new SerializedObject(target);
            serialized.FindProperty(property).objectReferenceValue = value;
            serialized.ApplyModifiedPropertiesWithoutUndo();
        }
    }
}