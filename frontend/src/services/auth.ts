import { clearCart } from './cart'

export type UserRole = 'CLIENTE' | 'EMPLEADO' | 'ADMINISTRADOR'

export interface AuthUser {
  id_usuario: number
  nombre_usuario: string
  correo: string
  telefono: string | null
  rol: UserRole
}

interface LoginResponse {
  success: boolean
  message: string
  data?: {
    usuario: AuthUser
    token: string
  }
}

type RegisterResponse = LoginResponse

interface ValidationResponse extends RegisterResponse {
  errors?: Record<string, string[]>
}

const apiBaseUrl = (import.meta.env.VITE_API_BASE_URL || '/api').replace(/\/$/, '')
const SESSION_KEY = 'mordisko.auth'
const SESSION_NOTICE_KEY = 'mordisko.auth.notice'
const LOGOUT_NOTICE_KEY = 'mordisko.auth.logout-notice'

export class AuthError extends Error {}

/** Role destinations backed by implemented application sections. */
export function getRoleHomePath(user: AuthUser): string {
  switch (user.rol) {
    case 'CLIENTE': return '/menu'
    case 'ADMINISTRADOR': return '/admin'
    case 'EMPLEADO': return '/pedidos/gestion'
  }
}

function clearPrivateSessionData(): void {
  sessionStorage.removeItem(SESSION_KEY)
  clearCart()
  sessionStorage.removeItem('mordisko.cart')
  window.dispatchEvent(new Event('mordisko:auth-changed'))
}

export function clearAuthSession(): void {
  clearPrivateSessionData()
  sessionStorage.setItem(SESSION_NOTICE_KEY, 'Tu sesión expiró. Inicia sesión nuevamente.')
  window.dispatchEvent(new Event('mordisko:session-expired'))
}

export function consumeAuthNotice(): string {
  const notice = sessionStorage.getItem(SESSION_NOTICE_KEY) || ''
  sessionStorage.removeItem(SESSION_NOTICE_KEY)
  return notice
}

export function consumeLogoutNotice(): { message: string; warning: boolean } {
  const raw = sessionStorage.getItem(LOGOUT_NOTICE_KEY) || ''
  sessionStorage.removeItem(LOGOUT_NOTICE_KEY)
  if (!raw) return { message: '', warning: false }
  try {
    const notice = JSON.parse(raw) as { message?: string; warning?: boolean }
    return { message: notice.message || '', warning: Boolean(notice.warning) }
  } catch {
    return { message: raw, warning: false }
  }
}

function recordLogoutNotice(message: string, warning = false): void {
  sessionStorage.removeItem(SESSION_NOTICE_KEY)
  sessionStorage.setItem(LOGOUT_NOTICE_KEY, JSON.stringify({ message, warning }))
}

export function handleUnauthorizedResponse(status: number, message?: string): boolean {
  if (status !== 401 && message !== 'Unauthenticated.') return false
  clearAuthSession()
  return true
}

export async function register(
  nombre_usuario: string,
  correo: string,
  telefono: string,
  contrasena: string,
): Promise<AuthUser> {
  let response: Response

  try {
    response = await fetch(`${apiBaseUrl}/register`, {
      method: 'POST',
      headers: { Accept: 'application/json', 'Content-Type': 'application/json' },
      body: JSON.stringify({ nombre_usuario, correo, telefono, contrasena }),
    })
  } catch {
    throw new AuthError('No pudimos conectar con el servidor. Revisa tu conexión e inténtalo de nuevo.')
  }

  const result = await response.json().catch(() => null) as ValidationResponse | null
  if (!response.ok || !result?.success || !result.data?.token || !result.data.usuario) {
    const validationMessage = result?.errors
      ? Object.values(result.errors).flat().join(' ')
      : null
    throw new AuthError(validationMessage || result?.message || 'No fue posible crear tu cuenta. Revisa los datos e inténtalo de nuevo.')
  }

  sessionStorage.setItem(SESSION_KEY, JSON.stringify({
    token: result.data.token,
    usuario: result.data.usuario,
  }))

  window.dispatchEvent(new Event('mordisko:auth-changed'))

  return result.data.usuario
}

export async function login(correo: string, contrasena: string): Promise<AuthUser> {
  let response: Response

  try {
    response = await fetch(`${apiBaseUrl}/login`, {
      method: 'POST',
      headers: { Accept: 'application/json', 'Content-Type': 'application/json' },
      body: JSON.stringify({ correo, contrasena }),
    })
  } catch {
    throw new AuthError('No pudimos conectar con el servidor. Revisa tu conexión e inténtalo de nuevo.')
  }

  const result = await response.json().catch(() => null) as LoginResponse | null

  if (!response.ok || !result?.success || !result.data?.token || !result.data.usuario) {
    if (response.status === 401) {
      throw new AuthError('El correo o la contraseña no son correctos.')
    }

    if (response.status === 422) {
      throw new AuthError(result?.message || 'Revisa los datos ingresados e inténtalo de nuevo.')
    }

    throw new AuthError(result?.message || 'No fue posible iniciar sesión. Inténtalo de nuevo.')
  }

  sessionStorage.setItem(SESSION_KEY, JSON.stringify({
    token: result.data.token,
    usuario: result.data.usuario,
  }))

  window.dispatchEvent(new Event('mordisko:auth-changed'))

  return result.data.usuario
}

export function getStoredUser(): AuthUser | null {
  try {
    const session = sessionStorage.getItem(SESSION_KEY)
    if (!session) return null

    const parsed = JSON.parse(session) as { usuario?: AuthUser }
    return parsed.usuario ?? null
  } catch {
    clearAuthSession()
    return null
  }
}

export function getAuthToken(): string | null {
  try {
    const session = sessionStorage.getItem(SESSION_KEY)
    return session ? (JSON.parse(session) as { token?: string }).token ?? null : null
  } catch {
    clearAuthSession()
    return null
  }
}

async function performLogout(): Promise<void> {
  const token = getAuthToken()
  if (!token) {
    clearPrivateSessionData()
    recordLogoutNotice('Sesión cerrada exitosamente')
    return
  }

  let response: Response
  try {
    response = await fetch(`${apiBaseUrl}/logout`, {
      method: 'POST',
      headers: { Accept: 'application/json', Authorization: `Bearer ${token}` },
    })
  } catch {
    clearPrivateSessionData()
    recordLogoutNotice('Sesión cerrada en este dispositivo, pero no pudimos confirmar el cierre con el servidor.', true)
    return
  }

  if (response.status === 401) {
    clearPrivateSessionData()
    recordLogoutNotice('Sesión cerrada exitosamente')
    return
  }
  if (!response.ok) {
    clearPrivateSessionData()
    recordLogoutNotice('Sesión cerrada en este dispositivo, pero el servidor no confirmó la invalidación.', true)
    return
  }
  clearPrivateSessionData()
  recordLogoutNotice('Sesión cerrada exitosamente')
}

let logoutInFlight: Promise<void> | null = null

export function logout(): Promise<void> {
  if (logoutInFlight) return logoutInFlight
  logoutInFlight = performLogout().finally(() => { logoutInFlight = null })
  return logoutInFlight
}
