"""widen journal timestamp columns to 64-bit BigInteger

Epoch-millisecond timestamps exceed 32-bit signed INTEGER max (2,147,483,647)
on PostgreSQL.

Revision ID: 0002_bigint_timestamps
Revises: 0001_initial
Create Date: 2027-01-02
"""
from __future__ import annotations

from alembic import op
import sqlalchemy as sa

revision = "0002_bigint_timestamps"
down_revision = "0001_initial"
branch_labels = None
depends_on = None


def upgrade() -> None:
    with op.batch_alter_table("journal_entries") as batch_op:
        batch_op.alter_column(
            "entry_date_ms",
            existing_type=sa.Integer(),
            type_=sa.BigInteger(),
            existing_nullable=False,
        )
        batch_op.alter_column(
            "day_bucket_ms",
            existing_type=sa.Integer(),
            type_=sa.BigInteger(),
            existing_nullable=False,
        )


def downgrade() -> None:
    with op.batch_alter_table("journal_entries") as batch_op:
        batch_op.alter_column(
            "day_bucket_ms",
            existing_type=sa.BigInteger(),
            type_=sa.Integer(),
            existing_nullable=False,
        )
        batch_op.alter_column(
            "entry_date_ms",
            existing_type=sa.BigInteger(),
            type_=sa.Integer(),
            existing_nullable=False,
        )
