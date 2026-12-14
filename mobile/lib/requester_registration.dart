import 'package:material_ui/material_ui.dart';

import 'account_form.dart';
import 'campus_theme.dart';
import 'campuscare_api.dart';

Future<String?> openRequesterRegistration(
  NavigatorState navigator,
  CampusCareApi api,
) => navigator.push<String>(
  MaterialPageRoute<String>(
    builder: (_) => RequesterRegistrationPage(api: api),
  ),
);

class RequesterRegistrationPage extends StatefulWidget {
  const RequesterRegistrationPage({super.key, required this.api});

  final CampusCareApi api;

  @override
  State<RequesterRegistrationPage> createState() =>
      _RequesterRegistrationPageState();
}

class _RequesterRegistrationPageState extends State<RequesterRegistrationPage> {
  final form = GlobalKey<FormState>();
  final username = TextEditingController();
  final password = TextEditingController();
  bool busy = false;
  String? error;

  @override
  void dispose() {
    username.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy || !validateCampusForm(form.currentState!)) return;
    setState(() {
      busy = true;
      error = null;
    });
    final name = username.text.trim();
    try {
      await widget.api.registerRequester(name, password.text);
      if (mounted) Navigator.pop(context, name);
    } on Exception catch (failure) {
      if (mounted) setState(() => error = failure.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: AccountFormLayout(
      title: 'Create a requester account',
      description: 'Report maintenance issues and track their progress.',
      onBack: () => Navigator.maybePop(context),
      child: AutofillGroup(
        child: Form(
          key: form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: username,
                readOnly: busy,
                textInputAction: TextInputAction.next,
                autocorrect: false,
                autofillHints: const [AutofillHints.newUsername],
                decoration: const InputDecoration(
                  labelText: 'Username',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: (value) =>
                    value!.trim().isEmpty ? 'Enter a username' : null,
              ),
              const SizedBox(height: 16),
              AccountPasswordField(
                controller: password,
                readOnly: busy,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.newPassword],
                helperText: 'Use at least 8 characters.',
                validator: (value) =>
                    value!.length < 8 ? 'Enter at least 8 characters' : null,
              ),
              const SizedBox(height: 16),
              AccountPasswordField(
                label: 'Confirm password',
                readOnly: busy,
                textInputAction: TextInputAction.done,
                validator: (value) =>
                    value != password.text ? 'Passwords must match' : null,
                onFieldSubmitted: (_) => submit(),
              ),
              if (error case final String message) ...[
                const SizedBox(height: 16),
                RequestNotice(
                  title: 'Could not create account',
                  message: message,
                  isError: true,
                ),
              ],
              const SizedBox(height: 24),
              AccountSubmitButton(
                label: 'Create account',
                pendingLabel: 'Creating account…',
                busy: busy,
                onPressed: submit,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
