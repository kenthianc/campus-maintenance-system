import 'package:material_ui/material_ui.dart';

import 'campus_theme.dart';
import 'campuscare_api.dart';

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
    child: Scaffold(
      appBar: AppBar(title: const Text('Create a requester account')),
      body: CampusContent(
        maxWidth: 480,
        child: AutofillGroup(
          child: Form(
            key: form,
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                const Text(
                  'Your account lets you submit and track maintenance requests.',
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: username,
                  readOnly: busy,
                  textInputAction: TextInputAction.next,
                  autocorrect: false,
                  autofillHints: const [AutofillHints.newUsername],
                  decoration: const InputDecoration(labelText: 'Username'),
                  validator: (value) =>
                      value!.trim().isEmpty ? 'Enter a username' : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: password,
                  readOnly: busy,
                  obscureText: true,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.newPassword],
                  decoration: const InputDecoration(
                    labelText: 'Password',
                    helperText: 'Use at least 8 characters.',
                  ),
                  validator: (value) =>
                      value!.length < 8 ? 'Enter at least 8 characters' : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  readOnly: busy,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Confirm password',
                  ),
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
                FilledButton(
                  onPressed: busy ? null : submit,
                  child: Text(busy ? 'Creating account…' : 'Create account'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
