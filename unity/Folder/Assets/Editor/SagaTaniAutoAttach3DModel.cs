using UnityEditor;
using UnityEngine;

[InitializeOnLoad]
internal static class SagaTaniAutoAttach3DModel
{
    private const string ModelPath = "Assets/UTS_KTM/Models/SagaTaniDevice/saga_tani_device.obj";
    private const string ChildName = "Model 3D Alat Saga Tani";
    private static readonly string[] PrefabPaths =
    {
        "Assets/UTS_KTM/AR_KTM.prefab",
        "Assets/UTS_KTM/Prefabs/AR_KTM2.prefab"
    };

    static SagaTaniAutoAttach3DModel()
    {
        EditorApplication.delayCall += AttachModelToTrackedImagePrefabs;
    }

    private static void AttachModelToTrackedImagePrefabs()
    {
        if (EditorApplication.isPlayingOrWillChangePlaymode)
            return;

        var model = AssetDatabase.LoadAssetAtPath<GameObject>(ModelPath);
        if (model == null)
            return;

        foreach (var prefabPath in PrefabPaths)
            AttachModel(prefabPath, model);
    }

    private static void AttachModel(string prefabPath, GameObject model)
    {
        var root = PrefabUtility.LoadPrefabContents(prefabPath);
        if (root == null)
            return;

        try
        {
            if (root.transform.Find(ChildName) != null)
                return;

            var instance = (GameObject)PrefabUtility.InstantiatePrefab(model, root.transform);
            if (instance == null)
                return;

            instance.name = ChildName;
            instance.transform.localPosition = Vector3.zero;
            instance.transform.localRotation = Quaternion.identity;
            instance.transform.localScale = Vector3.one;

            PrefabUtility.SaveAsPrefabAsset(root, prefabPath);
            Debug.Log($"Model 3D Saga Tani ditambahkan ke prefab {root.name}.");
        }
        finally
        {
            PrefabUtility.UnloadPrefabContents(root);
        }
    }
}
