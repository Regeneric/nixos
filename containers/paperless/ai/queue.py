import os

from django.db import transaction
from documents.models import Tag, Workflow, WorkflowAction, WorkflowTrigger

WORKFLOW = "HKK - Paperless AI"


@transaction.atomic
def configure(mode, name):
    if mode != "automatic":
        Workflow.objects.filter(name=WORKFLOW, enabled=True).update(enabled=False)

    if mode == "disabled":
        return

    tag, _ = Tag.objects.get_or_create(
        owner=None, name=name,
        defaults={"matching_algorithm": Tag.MATCH_NONE},
    )
    if tag.is_inbox_tag or tag.matching_algorithm != Tag.MATCH_NONE or tag.tn_parent_id:
        raise ValueError(f"AI requires a standalone tag without automatic matching: {name}")

    if mode != "automatic":
        return

    workflow, created = Workflow.objects.get_or_create(
        name=WORKFLOW, defaults={"enabled": False},
    )
    added = WorkflowTrigger.WorkflowTriggerType.DOCUMENT_ADDED
    assign = WorkflowAction.WorkflowActionType.ASSIGNMENT

    if created:
        workflow.triggers.create(type=added)
        action = workflow.actions.create(type=assign)
    else:
        trigger = workflow.triggers.get()
        action = workflow.actions.get()
        if trigger.type != added or action.type != assign or action.workflows.count() != 1:
            raise ValueError(f"Unexpected configuration of {WORKFLOW}")

    action.assign_tags.set([tag])
    if not workflow.enabled:
        workflow.enabled = True
        workflow.save(update_fields=["enabled"])


configure(os.environ["HKK_AI_MODE"], os.environ["HKK_AI_TAG"])