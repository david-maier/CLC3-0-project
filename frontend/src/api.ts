export type PostSummary = {
  id: number
  title: string
  author: string
  likes: number
  comments: number
}

export type Comment = {
  id: number
  body: string
  author: string
}

export type PostDetail = {
  id: number
  title: string
  body: string
  author: string
  likes: number
  comments: Comment[]
}

export type Session = { token: string; username: string }

const token = () => localStorage.getItem('token')

async function request<T>(path: string, options: RequestInit = {}): Promise<T> {
  const res = await fetch(`/api${path}`, {
    ...options,
    headers: {
      'Content-Type': 'application/json',
      ...(token() ? { Authorization: `Bearer ${token()}` } : {}),
    },
  })
  if (!res.ok) {
    const detail = await res.json().catch(() => null)
    throw new Error(detail?.detail ?? res.statusText)
  }
  return res.json() as Promise<T>
}

export const api = {
  login: (username: string, password: string) =>
    request<Session>('/login', { method: 'POST', body: JSON.stringify({ username, password }) }),
  listPosts: () => request<PostSummary[]>('/posts'),
  getPost: (id: number) => request<PostDetail>(`/posts/${id}`),
  createPost: (title: string, body: string) =>
    request<{ id: number }>('/posts', { method: 'POST', body: JSON.stringify({ title, body }) }),
  addComment: (id: number, body: string) =>
    request<{ id: number }>(`/posts/${id}/comments`, {
      method: 'POST',
      body: JSON.stringify({ body }),
    }),
  like: (id: number) =>
    request<{ likes: number; liked: boolean }>(`/posts/${id}/like`, { method: 'POST' }),
}
