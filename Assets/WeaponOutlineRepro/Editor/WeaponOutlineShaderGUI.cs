using UnityEditor;
using UnityEngine;

namespace WeaponOutlineRepro.Editor
{
    public class WeaponOutlineShaderGUI : ShaderGUI
    {
        const string ShowBlendHelpKey = "WeaponOutlineRepro.ShowBlendHelp";

        const string BlendHelp =
            "仅等级 8/9 生效，控制主色与副色的过渡。\n" +
            "波纹值 wave = sin(到 UV 中心的距离 × 12 − 2 × 时间)，范围 −1~1，形成向外扩散的环纹。\n" +
            "混合系数 t = smoothstep(起点, 终点, wave)：wave ≤ 起点 为纯主色，≥ 终点 为纯副色，中间平滑过渡。\n\n" +
            "· 起点终点靠近（如 0 / 0.1）：分界变硬，像条纹\n" +
            "· 起点终点拉开（如 −1 / 1）：过渡很柔\n" +
            "· 两者一起下移（如 −0.8 / −0.2）：副色占比变大\n" +
            "· 两者一起上移（如 0.5 / 1）：主色占比变大\n" +
            "· 起点 > 终点：主副色位置对调\n" +
            "· 两者不要相等，否则会出现除以 0";

        public override void OnGUI(MaterialEditor materialEditor, MaterialProperty[] properties)
        {
            foreach (MaterialProperty property in properties)
            {
                if ((property.flags & MaterialProperty.PropFlags.HideInInspector) != 0)
                    continue;

                materialEditor.ShaderProperty(property, property.displayName);

                if (property.name == "_OutlineColorBlendMax")
                    DrawBlendHelp();
            }

            EditorGUILayout.Space();
            materialEditor.RenderQueueField();
            materialEditor.EnableInstancingField();
            materialEditor.DoubleSidedGIField();
        }

        static void DrawBlendHelp()
        {
            bool show = EditorPrefs.GetBool(ShowBlendHelpKey, false);
            bool newShow = EditorGUILayout.Toggle("显示双色过渡说明", show);
            if (newShow != show)
                EditorPrefs.SetBool(ShowBlendHelpKey, newShow);
            if (newShow)
            {
                if (_helpStyle == null)
                    _helpStyle = new GUIStyle(EditorStyles.helpBox) { fontSize = 13, wordWrap = true };
                var content = new GUIContent(BlendHelp, EditorGUIUtility.IconContent("console.infoicon").image);
                GUILayout.Label(content, _helpStyle);
            }
        }

        static GUIStyle _helpStyle;
    }
}
