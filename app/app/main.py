"""Payments API.

A deliberately small service. The point of this repo is the platform around it,
but the one feature that matters for payments is implemented properly:
idempotency. A retried POST with the same Idempotency-Key never posts twice,
and the guarantee is enforced by a UNIQUE constraint in the database, so it
holds across many pods, not just inside one process.
"""

import hashlib
import json
import logging
import os
import uuid
from contextlib import asynccontextmanager
from datetime import UTC, datetime

from fastapi import Depends, FastAPI, Header, HTTPException, Response
from pydantic import BaseModel, Field
from sqlalchemy import DateTime, Integer, String, create_engine, select
from sqlalchemy.exc import IntegrityError, OperationalError
from sqlalchemy.orm import DeclarativeBase, Mapped, Session, mapped_column, sessionmaker

logging.basicConfig(
    level=os.getenv("LOG_LEVEL", "INFO"),
    format="%(asctime)s %(levelname)s %(name)s %(message)s",
)
log = logging.getLogger("payments")


def _database_url() -> str:
    url = os.getenv("DATABASE_URL", "sqlite:///./payments.db")
    # Azure Key Vault / Terraform usually hands us a plain postgresql:// URL.
    # Make sure SQLAlchemy uses the psycopg (v3) driver we ship.
    if url.startswith("postgresql://"):
        url = url.replace("postgresql://", "postgresql+psycopg://", 1)
    return url


class Base(DeclarativeBase):
    pass


class Payment(Base):
    __tablename__ = "payments"

    id: Mapped[str] = mapped_column(String(36), primary_key=True)
    # UNIQUE is what makes idempotency safe under concurrency.
    idempotency_key: Mapped[str] = mapped_column(String(128), unique=True, index=True)
    request_hash: Mapped[str] = mapped_column(String(64))
    from_account: Mapped[str] = mapped_column(String(64))
    to_account: Mapped[str] = mapped_column(String(64))
    amount_cents: Mapped[int] = mapped_column(Integer)  # integers, never floats, for money
    currency: Mapped[str] = mapped_column(String(3))
    status: Mapped[str] = mapped_column(String(16), default="COMPLETED")
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))


_engine = None
_SessionLocal = None


def init_engine(url: str | None = None) -> None:
    """(Re)initialise the engine. Tests call this with an in-memory database."""
    global _engine, _SessionLocal
    url = url or _database_url()
    kwargs: dict = {"pool_pre_ping": True}
    if url.startswith("sqlite"):
        kwargs["connect_args"] = {"check_same_thread": False}
        if ":memory:" in url:
            from sqlalchemy.pool import StaticPool

            kwargs["poolclass"] = StaticPool
    _engine = create_engine(url, **kwargs)
    _SessionLocal = sessionmaker(bind=_engine, expire_on_commit=False)
    Base.metadata.create_all(_engine)


@asynccontextmanager
async def lifespan(_: FastAPI):
    if _engine is None:
        init_engine()
    yield


app = FastAPI(title="Payments API", version="1.0.0", lifespan=lifespan)


def get_session():
    with _SessionLocal() as session:
        yield session


class PaymentIn(BaseModel):
    from_account: str = Field(min_length=1, max_length=64)
    to_account: str = Field(min_length=1, max_length=64)
    amount_cents: int = Field(gt=0, le=1_000_000_00)
    currency: str = Field(default="CAD", min_length=3, max_length=3)


class PaymentOut(BaseModel):
    id: str
    from_account: str
    to_account: str
    amount_cents: int
    currency: str
    status: str
    created_at: datetime


def _hash(p: PaymentIn) -> str:
    return hashlib.sha256(json.dumps(p.model_dump(), sort_keys=True).encode()).hexdigest()


def _out(row: Payment) -> PaymentOut:
    created = row.created_at
    if created.tzinfo is None:  # sqlite drops tzinfo
        created = created.replace(tzinfo=UTC)
    return PaymentOut(
        id=row.id,
        from_account=row.from_account,
        to_account=row.to_account,
        amount_cents=row.amount_cents,
        currency=row.currency,
        status=row.status,
        created_at=created,
    )


@app.get("/health")
def health():
    """Liveness: the process is up. Does not touch the database."""
    return {"status": "ok"}


@app.get("/ready")
def ready(session: Session = Depends(get_session)):
    """Readiness: the process can serve traffic, which needs the database."""
    try:
        session.execute(select(1))
    except OperationalError:
        raise HTTPException(status_code=503, detail="database unavailable") from None
    return {"status": "ready"}


@app.post("/payments", response_model=PaymentOut, status_code=201)
def create_payment(
    body: PaymentIn,
    response: Response,
    idempotency_key: str = Header(..., min_length=8, max_length=128),
    session: Session = Depends(get_session),
):
    req_hash = _hash(body)

    existing = session.scalar(select(Payment).where(Payment.idempotency_key == idempotency_key))
    if existing:
        return _replay(existing, req_hash, response)

    row = Payment(
        id=str(uuid.uuid4()),
        idempotency_key=idempotency_key,
        request_hash=req_hash,
        from_account=body.from_account,
        to_account=body.to_account,
        amount_cents=body.amount_cents,
        currency=body.currency.upper(),
        status="COMPLETED",
        created_at=datetime.now(UTC),
    )
    session.add(row)
    try:
        session.commit()
    except IntegrityError:
        # Two requests with the same key raced. The UNIQUE constraint let only
        # one win; the loser reads the winner's row and replays it.
        session.rollback()
        winner = session.scalar(select(Payment).where(Payment.idempotency_key == idempotency_key))
        if winner is None:
            raise
        return _replay(winner, req_hash, response)

    log.info("payment created id=%s amount_cents=%s", row.id, row.amount_cents)
    return _out(row)


def _replay(existing: Payment, req_hash: str, response: Response) -> PaymentOut:
    if existing.request_hash != req_hash:
        # Same key, different body: a client bug. Refuse rather than guess.
        raise HTTPException(
            status_code=409,
            detail="Idempotency-Key was already used with a different request body",
        )
    response.status_code = 200
    response.headers["Idempotent-Replay"] = "true"
    return _out(existing)


@app.get("/payments/{payment_id}", response_model=PaymentOut)
def get_payment(payment_id: str, session: Session = Depends(get_session)):
    row = session.get(Payment, payment_id)
    if row is None:
        raise HTTPException(status_code=404, detail="payment not found")
    return _out(row)
