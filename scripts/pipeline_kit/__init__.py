"""Shared pipeline logic for GitLab CI and GitHub Actions.

Both CI platforms call the same code (``python -m pipeline_kit ...``) so security gates, promotion rules,
approvals, Teams alerts and Jira tickets behave identically wherever a pipeline runs.
"""

__version__ = "1.0.0"
