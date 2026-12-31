import os
import re
from pathlib import Path

from django.contrib.auth import get_user_model
from django.contrib.auth.models import Permission
from django.db import transaction
from rest_framework.authtoken.models import Token

USERNAME = "paperless-ai"
MARKER = "HKK Paperless AI"
PERMISSIONS = [
    "view_document", "change_document",
    "view_note", "add_note",
    "view_tag", "add_tag",
    "view_correspondent", "add_correspondent",
    "view_documenttype", "add_documenttype",
]


@transaction.atomic
def configure(enabled):
    users = get_user_model().objects
    user = users.filter(username=USERNAME).first()

    if user and (
        user.first_name != MARKER or user.is_staff or user.is_superuser
        or user.has_usable_password() or user.groups.exists()
    ):
        raise ValueError("Existing paperless-ai account is not managed by HKK")

    if not enabled:
        if user:
            Token.objects.filter(user=user).delete()
            user.user_permissions.clear()
            users.filter(pk=user.pk).update(is_active=False)
        return

    key = (Path(os.environ["CREDENTIALS_DIRECTORY"]) / "ai-token").read_text().strip()
    if not re.fullmatch(r"[0-9a-f]{40}", key):
        raise ValueError("Invalid Paperless AI token")

    if user is None:
        user = users.create_user(username=USERNAME, password=None, first_name=MARKER)
    elif not user.is_active:
        user.is_active = True
        user.save(update_fields=["is_active"])

    permissions = Permission.objects.filter(
        content_type__app_label="documents",
        codename__in=PERMISSIONS,
    )
    if permissions.count() != len(PERMISSIONS):
        raise ValueError("Missing Paperless AI permissions")

    user.user_permissions.set(permissions)
    Token.objects.filter(user=user).exclude(key=key).delete()
    Token.objects.get_or_create(user=user, key=key)


configure(os.environ["HKK_AI_ENABLED"] == "true")