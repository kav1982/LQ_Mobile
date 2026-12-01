using System.Linq;
using UnityEngine;

namespace FX
{
    /// <summary>
    /// Restarts every particle system under this object every <see cref="interval"/> seconds
    /// in Play mode, so one-shot skill FX keep cycling in preview scenes.
    /// </summary>
    [DisallowMultipleComponent]
    public sealed class FXAutoReplay : MonoBehaviour
    {
        public float interval = 3f;

        ParticleSystem[] _roots;
        float _next;

        void Start()
        {
            // Only the topmost systems: Play(true) covers their children, and playing a
            // sub-emitter directly would make it emit on its own.
            _roots = GetComponentsInChildren<ParticleSystem>(true)
                .Where(ps => ps.transform.parent == null
                             || ps.transform.parent.GetComponentInParent<ParticleSystem>(true) == null)
                .ToArray();
            _next = Time.time + interval;
        }

        void Update()
        {
            if (Time.time < _next)
                return;
            _next = Time.time + Mathf.Max(0.1f, interval);
            foreach (var ps in _roots)
            {
                if (ps == null)
                    continue;
                // Stop resets time to 0; Play alone would just continue a still-playing system.
                ps.Stop(true, ParticleSystemStopBehavior.StopEmittingAndClear);
                ps.Play(true);
            }
        }
    }
}
