using UnityEngine;
using UnityEngine.EventSystems;

public class SwiperotateTaggedObject : MonoBehaviour, IDragHandler
{
    [SerializeField] private float swipeSensitivity = 0.2f;
    private GameObject modelObject;

    public void OnDrag(PointerEventData eventData)
    {
        if (modelObject == null)
            modelObject = GameObject.FindGameObjectWithTag("modelObject");

        if (modelObject == null)
            return;

        float angle = eventData.delta.x * swipeSensitivity;
        modelObject.transform.Rotate(0f, angle, 0f, Space.Self);
    }
}