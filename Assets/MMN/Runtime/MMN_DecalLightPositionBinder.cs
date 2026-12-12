using UnityEngine;

/// <summary>
/// MMN/FX/ObjectDecalLight_StreetLamp_BG reads _LightPositionWS (xyz position, w range) from
/// the client behaviour DecalLightPositionSetter, which has no serialized fields and is not in
/// this project. The values left in the shipped materials equal the decal node's world
/// position and its scale, so that is what is written here through a material property block.
/// The shipped data does not show whether the scale is local or world; world scale is used.
/// </summary>
[ExecuteAlways]
[DisallowMultipleComponent]
public sealed class MMN_DecalLightPositionBinder : MonoBehaviour
{
    static readonly int PosId = Shader.PropertyToID("_LightPositionWS");

    MaterialPropertyBlock _block;

    void LateUpdate()
    {
        var renderer = GetComponent<Renderer>();
        if (renderer == null) return;

        if (_block == null) _block = new MaterialPropertyBlock();
        renderer.GetPropertyBlock(_block);

        Vector3 pos = transform.position;
        _block.SetVector(PosId, new Vector4(pos.x, pos.y, pos.z, transform.lossyScale.x));

        renderer.SetPropertyBlock(_block);
    }
}
