import { FormEvent, useEffect, useState } from 'react'
import { api, PostDetail, PostSummary } from './api'

function Login({ onLogin }: { onLogin: (username: string) => void }) {
  const [username, setUsername] = useState('')
  const [password, setPassword] = useState('')
  const [error, setError] = useState<string | null>(null)

  const submit = async (e: FormEvent) => {
    e.preventDefault()
    try {
      const session = await api.login(username, password)
      localStorage.setItem('token', session.token)
      onLogin(session.username)
    } catch (err) {
      setError((err as Error).message)
    }
  }

  return (
    <form onSubmit={submit}>
      <h2>Log in</h2>
      <input placeholder="username" value={username} onChange={(e) => setUsername(e.target.value)} />
      <input
        type="password"
        placeholder="password"
        value={password}
        onChange={(e) => setPassword(e.target.value)}
      />
      <button type="submit">Log in</button>
      {error && <p>{error}</p>}
    </form>
  )
}

function PostList({ onOpen }: { onOpen: (id: number) => void }) {
  const [posts, setPosts] = useState<PostSummary[]>([])
  const [title, setTitle] = useState('')
  const [body, setBody] = useState('')

  const load = () => api.listPosts().then(setPosts)
  useEffect(() => {
    load()
  }, [])

  const submit = async (e: FormEvent) => {
    e.preventDefault()
    await api.createPost(title, body)
    setTitle('')
    setBody('')
    load()
  }

  return (
    <>
      <form onSubmit={submit}>
        <h2>New post</h2>
        <input placeholder="title" value={title} onChange={(e) => setTitle(e.target.value)} />
        <textarea placeholder="body" value={body} onChange={(e) => setBody(e.target.value)} />
        <button type="submit">Create post</button>
      </form>
      <h2>Posts</h2>
      {posts.map((p) => (
        <article key={p.id}>
          <a onClick={() => onOpen(p.id)}>{p.title}</a>
          <div>
            by {p.author} · {p.likes} likes · {p.comments} comments
          </div>
        </article>
      ))}
    </>
  )
}

function PostView({ id, onBack }: { id: number; onBack: () => void }) {
  const [post, setPost] = useState<PostDetail | null>(null)
  const [body, setBody] = useState('')

  const load = () => api.getPost(id).then(setPost)
  useEffect(() => {
    load()
  }, [id])

  if (!post) return <p>Loading…</p>

  const comment = async (e: FormEvent) => {
    e.preventDefault()
    await api.addComment(id, body)
    setBody('')
    load()
  }

  return (
    <>
      <a onClick={onBack}>← back</a>
      <h2>{post.title}</h2>
      <p>{post.body}</p>
      <div>by {post.author}</div>
      <button
        onClick={async () => {
          await api.like(id)
          load()
        }}
      >
        ♥ {post.likes}
      </button>
      <h3>Comments</h3>
      {post.comments.map((c) => (
        <article key={c.id}>
          <b>{c.author}</b>: {c.body}
        </article>
      ))}
      <form onSubmit={comment}>
        <textarea placeholder="your comment" value={body} onChange={(e) => setBody(e.target.value)} />
        <button type="submit">Add comment</button>
      </form>
    </>
  )
}

export default function App() {
  const [user, setUser] = useState<string | null>(localStorage.getItem('username'))
  const [postId, setPostId] = useState<number | null>(null)

  const login = (name: string) => {
    localStorage.setItem('username', name)
    setUser(name)
  }

  const logout = () => {
    localStorage.clear()
    setUser(null)
  }

  return (
    <>
      <header>
        <h1>Mini Forum</h1>
        {user && (
          <div>
            {user} · <a onClick={logout}>log out</a>
          </div>
        )}
      </header>
      {!user ? (
        <Login onLogin={login} />
      ) : postId !== null ? (
        <PostView id={postId} onBack={() => setPostId(null)} />
      ) : (
        <PostList onOpen={setPostId} />
      )}
    </>
  )
}
