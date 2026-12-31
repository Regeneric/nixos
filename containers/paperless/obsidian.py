import json
import os
import re
from pathlib import Path

from django.contrib.auth import get_user_model
from django.contrib.auth.models import Permission
from django.db import transaction
from documents.models import Document, Tag, Workflow, WorkflowAction, WorkflowTrigger
from documents.permissions import set_permissions_for_objects
from rest_framework.authtoken.models import Token

USERNAME = "obsidian-sync"
WORKFLOW = "HKK - Paperless Sync"


@transaction.atomic
def configure(enabled):
    users = get_user_model().objects
    user = users.filter(username=USERNAME).first()

    if user and (user.is_staff or user.is_superuser or user.has_usable_password() or user.groups.exists()):
        raise ValueError("Existing obsidian-sync account is not a service account")

    if not enabled:
        Workflow.objects.filter(name=WORKFLOW).update(enabled=False)
        if user:
            Token.objects.filter(user=user).delete()
            users.filter(pk=user.pk).update(is_active=False)
        return

    key = (Path(os.environ["CREDENTIALS_DIRECTORY"]) / "obsidian-token").read_text().strip()
    if not re.fullmatch(r"[0-9a-f]{40}", key):
        raise ValueError("Invalid Paperless Sync token")

    if user is None:
        user = users.create_user(username=USERNAME, password=None)
    elif not user.is_active:
        user.is_active = True
        user.save(update_fields=["is_active"])

    user.user_permissions.set(Permission.objects.filter(
        content_type__app_label="documents",
        codename__in=[
            "view_document", "view_tag", "view_correspondent",
            "view_documenttype", "view_storagepath", "view_note",
        ],
    ))
    Token.objects.filter(user=user).exclude(key=key).delete()
    Token.objects.get_or_create(user=user, key=key)

    for name in json.loads(os.environ["HKK_VAULT_TAGS"]):
        Tag.objects.get_or_create(
            owner=None, name__iexact=name,
            defaults={"name": name, "matching_algorithm": Tag.MATCH_NONE},
        )

    workflow, created = Workflow.objects.update_or_create(
        name=WORKFLOW, defaults={"enabled": True},
    )
    if created:
        types = WorkflowTrigger.WorkflowTriggerType
        workflow.triggers.create(type=types.DOCUMENT_ADDED)
        workflow.triggers.create(type=types.DOCUMENT_UPDATED)
        action = workflow.actions.create(type=WorkflowAction.WorkflowActionType.ASSIGNMENT)
        action.assign_view_users.add(user)

    set_permissions_for_objects(
        {"view": {"users": [user.pk]}},
        Document,
        Document.objects.filter(owner__isnull=False).values_list("pk", flat=True),
        merge=True,
    )


configure(os.environ["HKK_OBSIDIAN_SYNC"] == "true")