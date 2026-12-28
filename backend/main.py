import hashlib
import hmac
import os

from fastapi import Depends, FastAPI, Header, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel
from sqlalchemy import ForeignKey, UniqueConstraint, create_engine, func, select
from sqlalchemy.orm import DeclarativeBase, Mapped, Session, mapped_column, relationship

# The DATABASE login details are saved in the env
DATABASE_URL = os.getenv("DATABASE_URL", "sqlite:///./forum.db")
SECRET = os.getenv("SECRET_KEY", "dev-secret")

engine = create_engine(DATABASE_URL)

class Base(DeclarativeBase):
    pass


class User(Base):
    __tablename__ = "users"
    id: Mapped[int] = mapped_column(primary_key=True)
    username: Mapped[str] = mapped_column(unique=True)
    password_hash: Mapped[str]


class Post(Base):
    __tablename__ = "posts"
    id: Mapped[int] = mapped_column(primary_key=True)
    title: Mapped[str]
    body: Mapped[str]
    author_id: Mapped[int] = mapped_column(ForeignKey("users.id"))
    author: Mapped[User] = relationship()
    comments: Mapped[list["Comment"]] = relationship(cascade="all, delete-orphan")
    likes: Mapped[list["Like"]] = relationship(cascade="all, delete-orphan")


class Comment(Base):
    __tablename__ = "comments"
    id: Mapped[int] = mapped_column(primary_key=True)
    body: Mapped[str]
    post_id: Mapped[int] = mapped_column(ForeignKey("posts.id"))
    author_id: Mapped[int] = mapped_column(ForeignKey("users.id"))
    author: Mapped[User] = relationship()


class Like(Base):
    __tablename__ = "likes"
    __table_args__ = (UniqueConstraint("post_id", "user_id"),)
    id: Mapped[int] = mapped_column(primary_key=True)
    post_id: Mapped[int] = mapped_column(ForeignKey("posts.id"))
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id"))


app = FastAPI(title="Mini Forum")
app.add_middleware(
    CORSMiddleware, allow_origins=["*"], allow_methods=["*"], allow_headers=["*"]
)


@app.on_event("startup")
def startup() -> None:
    Base.metadata.create_all(engine)


def db():
    with Session(engine) as session:
        yield session


def hash_password(password: str) -> str:
    return hashlib.sha256((SECRET + password).encode()).hexdigest()


def make_token(user: User) -> str:
    sig = hmac.new(SECRET.encode(), user.username.encode(), hashlib.sha256).hexdigest()
    return f"{user.username}.{sig}"


def current_user(
    authorization: str = Header(default=""), session: Session = Depends(db)
) -> User:
    token = authorization.removeprefix("Bearer ").strip()
    username, _, sig = token.partition(".")
    expected = hmac.new(SECRET.encode(), username.encode(), hashlib.sha256).hexdigest()
    user = session.scalar(select(User).where(User.username == username))
    if not user or not hmac.compare_digest(sig, expected):
        raise HTTPException(401, "invalid token")
    return user


class Credentials(BaseModel):
    username: str
    password: str


class PostIn(BaseModel):
    title: str
    body: str


class CommentIn(BaseModel):
    body: str


@app.get("/healthz")
def healthz() -> dict:
    return {"status": "ok"}


@app.post("/api/login")
def login(creds: Credentials, session: Session = Depends(db)) -> dict:
    """Logs in, creating the user on first use."""
    user = session.scalar(select(User).where(User.username == creds.username))
    if user is None:
        user = User(username=creds.username, password_hash=hash_password(creds.password))
        session.add(user)
        session.commit()
    elif user.password_hash != hash_password(creds.password):
        raise HTTPException(401, "wrong password")
    return {"token": make_token(user), "username": user.username}


@app.get("/api/posts")
def list_posts(session: Session = Depends(db)) -> list[dict]:
    posts = session.scalars(select(Post).order_by(Post.id.desc())).all()
    return [
        {
            "id": p.id,
            "title": p.title,
            "author": p.author.username,
            "likes": len(p.likes),
            "comments": len(p.comments),
        }
        for p in posts
    ]


@app.post("/api/posts", status_code=201)
def create_post(
    data: PostIn, session: Session = Depends(db), user: User = Depends(current_user)
) -> dict:
    post = Post(title=data.title, body=data.body, author_id=user.id)
    session.add(post)
    session.commit()
    return {"id": post.id}


@app.get("/api/posts/{post_id}")
def get_post(post_id: int, session: Session = Depends(db)) -> dict:
    post = session.get(Post, post_id)
    if post is None:
        raise HTTPException(404, "post not found")
    return {
        "id": post.id,
        "title": post.title,
        "body": post.body,
        "author": post.author.username,
        "likes": len(post.likes),
        "comments": [
            {"id": c.id, "body": c.body, "author": c.author.username} for c in post.comments
        ],
    }


@app.post("/api/posts/{post_id}/comments", status_code=201)
def add_comment(
    post_id: int,
    data: CommentIn,
    session: Session = Depends(db),
    user: User = Depends(current_user),
) -> dict:
    if session.get(Post, post_id) is None:
        raise HTTPException(404, "post not found")
    comment = Comment(body=data.body, post_id=post_id, author_id=user.id)
    session.add(comment)
    session.commit()
    return {"id": comment.id}


@app.post("/api/posts/{post_id}/like")
def toggle_like(
    post_id: int, session: Session = Depends(db), user: User = Depends(current_user)
) -> dict:
    if session.get(Post, post_id) is None:
        raise HTTPException(404, "post not found")
    like = session.scalar(
        select(Like).where(Like.post_id == post_id, Like.user_id == user.id)
    )
    if like is None:
        session.add(Like(post_id=post_id, user_id=user.id))
    else:
        session.delete(like)
    session.commit()
    count = session.scalar(select(func.count()).select_from(Like).where(Like.post_id == post_id))
    return {"likes": count, "liked": like is None}
