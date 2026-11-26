using DungeonImport.Editor;
using UnityEditor;

namespace Pearon.Editor
{
    /// <summary>
    /// Thin menu wrapper around the shared dungeon pack importer for Pearon (Catacomb).
    /// </summary>
    public static class PearonImporter
    {
        const string Dungeon = "Pearon";

        [MenuItem("Tools/Pearon/1. Import Room Assets")]
        public static void ImportAll() => DungeonPackImporter.ImportAll(Dungeon);

        [MenuItem("Tools/Pearon/2. Build Dungeon Scene")]
        public static void BuildScene() => DungeonPackImporter.BuildScene(Dungeon);
    }
}
