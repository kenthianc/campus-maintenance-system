from django import forms
from django.contrib.auth.forms import AuthenticationForm

from accounts.models import User

from .models import MaintenanceRequest


class WebLoginForm(AuthenticationForm):
    def confirm_login_allowed(self, user):
        super().confirm_login_allowed(user)
        if user.role != User.Role.MAINTENANCE_ADMINISTRATOR:
            raise forms.ValidationError('Maintenance Administrator access required.', code='invalid_role')


class AssignmentForm(forms.Form):
    technician = forms.ModelChoiceField(
        queryset=User.objects.filter(role=User.Role.TECHNICIAN, is_active=True),
        widget=forms.Select(attrs={'class': 'form-select'}),
        error_messages={
            'required': 'Select an active technician and try again.',
            'invalid_choice': 'Select an active technician and try again.',
        },
    )
    notes = forms.CharField(
        required=False,
        widget=forms.Textarea(attrs={'class': 'form-control', 'rows': 2}),
    )


class StatusForm(forms.Form):
    status = forms.ChoiceField(
        widget=forms.Select(attrs={'class': 'form-select'}),
        error_messages={
            'required': 'Select an available status and try again.',
            'invalid_choice': 'Select an available status and try again.',
        },
    )
    notes = forms.CharField(
        required=False,
        widget=forms.Textarea(attrs={'class': 'form-control', 'rows': 2}),
    )

    def __init__(self, *args, allowed, **kwargs):
        super().__init__(*args, **kwargs)
        self.set_allowed_statuses(allowed)

    def set_allowed_statuses(self, allowed):
        self.fields['status'].choices = [
            choice for choice in MaintenanceRequest.Status.choices if choice[0] in allowed
        ]
