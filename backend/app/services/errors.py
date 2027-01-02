"""Domain errors mapped to HTTP responses by the API layer (no stack traces leak)."""
from __future__ import annotations


class DomainError(Exception):
    status_code = 400
    code = "domain_error"

    def __init__(self, message: str = ""):
        super().__init__(message or self.code)
        self.message = message or self.code


class EmailAlreadyExists(DomainError):
    status_code = 409
    code = "email_exists"


class InvalidCredentials(DomainError):
    status_code = 401
    code = "invalid_credentials"


class InvalidToken(DomainError):
    status_code = 401
    code = "invalid_token"


class NotFound(DomainError):
    status_code = 404
    code = "not_found"


class Forbidden(DomainError):
    status_code = 403
    code = "forbidden"


class InvalidCursor(DomainError):
    status_code = 400
    code = "invalid_cursor"
