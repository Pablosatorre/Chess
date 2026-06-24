export const isEnvBrowser = () => !window.invokeNative

const resourceName = window.GetParentResourceName ? GetParentResourceName(): 'Chess'

export async function fetchNui(name, data = {}) {
  if (isEnvBrowser()) {
    console.log('[NUI mock] fetchNui:', name, data)
    return { ok: true }
  }
  const resp = await fetch(`https://${resourceName}/${name}`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(data),
  })
  return resp.json()
}
