import json
import os
import re
import runpy
import socket
from pathlib import Path

from django.db import transaction
from django.db.models import Q
from django.utils import timezone
from documents.models import Correspondent, Document, DocumentType, Note, Tag
from documents.search import get_backend
from rest_framework.authtoken.models import Token

env = os.environ


def account():
    key = (Path(env["CREDENTIALS_DIRECTORY"]) / "ai-token").read_text().strip()
    return Token.objects.select_related("user").get(
        key=key, user__username="paperless-ai", user__is_active=True,
        user__first_name="HKK Paperless AI",
    ).user


def analyze(text):
    data = text.encode()
    if not data.strip() or len(data) > 120000:
        raise ValueError("Invalid input size")
    with socket.socket(socket.AF_UNIX) as sock:
        sock.settimeout(215)
        sock.connect(env["HKK_AI_SOCKET"])
        sock.sendall(data)
        sock.shutdown(socket.SHUT_WR)
        with sock.makefile("rb") as stream:
            result = json.loads(stream.read(262144))
    return runpy.run_path(env["HKK_AI_SCHEMA"])["checked"](result, text)


def plain(value):
    return re.sub(r"([\\`*_{}\[\]<>#!|])", r"\\\1", " ".join(value.split()))


def render(result):
    lines = ["## " + plain(result["title"]), "", plain(result["summary"])]
    if result["obligations"]:
        lines += ["", "### Wymagane działania"]
        for item in result["obligations"]:
            lines.append("- [ ] " + plain(item["description"]))
            if item["deadline"]:
                lines.append("  - Termin: " + plain(item["deadline"]))
            lines.append("  - Źródło: „" + plain(item["source"]) + "”")
    if result["risks"]:
        lines += ["", "### Ryzyka"]
        lines.extend("- " + plain(risk) for risk in result["risks"])
    return "\n".join(lines)


def label(model, name):
    name = " ".join(name.split())
    if not name or len(name) > model._meta.get_field("name").max_length:
        raise ValueError("Invalid label")
    return model.objects.get_or_create(
        owner=None, name__iexact=name,
        defaults={"name": name, "matching_algorithm": model.MATCH_NONE},
    )[0]


@transaction.atomic
def save(queue, old, trigger, result):
    user = account()
    doc = queue.select_for_update(of=("self",)).get(pk=old.pk)
    if doc.modified != old.modified or doc.content != old.content:
        return
    if not doc.correspondent_id and result["correspondent"]:
        doc.correspondent = label(Correspondent, result["correspondent"])
    if not doc.document_type_id and result["document_type"]:
        doc.document_type = label(DocumentType, result["document_type"])
    for name in result["tags"]:
        tag = label(Tag, name)
        if not tag.is_inbox_tag and not tag.tn_parent_id and tag.pk != trigger.pk:
            doc.tags.add(tag)
    Note.objects.update_or_create(
        document=doc, user=user,
        defaults={"note": render(result), "format": Note.Format.MARKDOWN},
    )
    doc.tags.remove(trigger)
    doc.modified = timezone.now()
    doc.save(update_fields=["correspondent", "document_type", "modified"])
    transaction.on_commit(lambda: get_backend().add_or_update(doc))


def main():
    trigger = Tag.objects.get(
        name=env["HKK_AI_TAG"], owner=None, is_inbox_tag=False,
        tn_parent=None, matching_algorithm=Tag.MATCH_NONE,
    )
    queue = Document.objects.filter(
        Q(owner=None) | Q(owner__username=env["HKK_AI_OWNER"]),
        tags=trigger, root_document=None,
    )
    for doc in queue.order_by("modified", "pk").iterator():
        marker = Path(env["STATE_DIRECTORY"]) / str(doc.pk)
        version = doc.modified.isoformat()
        if marker.exists() and marker.read_text() == version:
            continue
        account()
        try:
            result = analyze(doc.content)
            save(queue, doc, trigger, result)
        except Exception as error:
            marker.write_text(version)
            raise SystemExit(f"Document {doc.pk}: {type(error).__name__}") from None
        marker.unlink(missing_ok=True)
        return


main()