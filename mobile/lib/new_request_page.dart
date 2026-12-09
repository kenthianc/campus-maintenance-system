import 'dart:async';
import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import 'campus_theme.dart';
import 'campuscare_api.dart';
import 'request_draft.dart';

class NewRequestPage extends StatefulWidget {
  const NewRequestPage({
    super.key,
    required this.api,
    required this.accountId,
    this.draftStore,
    this.imagePicker,
  });

  final CampusCareApi api;
  final int accountId;
  final RequestDraftStore? draftStore;
  final ImagePicker? imagePicker;

  @override
  State<NewRequestPage> createState() => _NewRequestPageState();
}

class _NewRequestPageState extends State<NewRequestPage> {
  final formKey = GlobalKey<FormState>();
  final title = TextEditingController();
  final description = TextEditingController();
  final caption = TextEditingController();
  late final store =
      widget.draftStore ??
      RequestDraftStore(accountId: widget.accountId, apiBase: apiBase);
  late final picker = widget.imagePicker ?? ImagePicker();

  List<dynamic> buildings = [];
  List<dynamic> facilities = [];
  List<dynamic> categories = [];
  int? building;
  int? facility;
  int? category;
  String submissionKey = const Uuid().v4();
  File? photo;
  int? requestId;
  String? reference;
  bool submitting = false;
  bool picking = false;
  bool loadingDraft = true;
  bool loadingCatalog = true;
  bool loadingRooms = false;
  int roomLoadGeneration = 0;
  bool draftLoadFailed = false;
  String? draftError;
  String? catalogError;
  String? roomsError;
  String? actionError;
  String? pendingAction;

  bool get busy => pendingAction != null;
  bool get editing => !busy && !submitting && requestId == null;
  String? get photoName => photo?.uri.pathSegments.last;

  @override
  void initState() {
    super.initState();
    unawaited(restoreDraft());
  }

  @override
  void dispose() {
    title.dispose();
    description.dispose();
    caption.dispose();
    super.dispose();
  }

  Future<void> restoreDraft() async {
    setState(() {
      loadingDraft = true;
      draftLoadFailed = false;
    });
    try {
      final draft = await store.load();
      if (!mounted) return;
      if (draft != null) {
        title.text = draft['title'] as String? ?? '';
        description.text = draft['description'] as String? ?? '';
        caption.text = draft['caption'] as String? ?? '';
        building = draft['building'] as int?;
        facility = draft['facility'] as int?;
        category = draft['category'] as int?;
        submissionKey = draft['submissionKey'] as String;
        requestId = draft['requestId'] as int?;
        reference = draft['reference'] as String?;
        submitting = draft['submitting'] == true;
        if (draft['photo'] case final String name) {
          photo = await store.photo(name);
        }
        if (draft['picking'] == true && Platform.isAndroid) {
          try {
            final recovered = await picker.retrieveLostData();
            if (recovered.files case [final selected, ...]) {
              photo = await store.savePhoto(selected);
            } else if (recovered.exception != null) {
              actionError =
                  'Could not recover the selected photo. Choose it again.';
            }
          } on Exception {
            actionError =
                'Could not recover the selected photo. Choose it again.';
          }
          if (mounted) await saveDraft();
        }
      }
      if (!mounted) return;
      setState(() => loadingDraft = false);
      if (requestId == null && !submitting) await loadCatalog();
    } on Exception {
      if (mounted) {
        setState(() {
          draftLoadFailed = true;
          loadingDraft = false;
        });
      }
    }
  }

  Future<void> loadCatalog({bool refresh = false}) async {
    setState(() {
      loadingCatalog = true;
      catalogError = null;
    });
    int? selectedBuilding = building;
    try {
      final lists = await Future.wait([
        widget.api.getCatalog('/buildings/', refresh: refresh),
        widget.api.getCatalog('/categories/', refresh: refresh),
      ]);
      if (!mounted) return;
      if (selectedBuilding == null && facility != null) {
        try {
          final savedRoom = await widget.api.get(
            '/facilities/$facility/',
          ) as Map<String, dynamic>;
          selectedBuilding = savedRoom['building'] as int;
        } on ApiRequestError catch (error) {
          if (error.statusCode != 404) rethrow;
        }
      }
      if (!mounted) return;
      setState(() {
        buildings = lists.first;
        categories = lists.last;
        building = buildings.any((item) => item['id'] == selectedBuilding)
            ? selectedBuilding
            : null;
        if (building == null) {
          facility = null;
          facilities = [];
          roomsError = null;
          loadingRooms = false;
          roomLoadGeneration++;
        }
        if (!categories.any((item) => item['id'] == category)) category = null;
      });
      if (building case final int id) await loadRooms(id, refresh: refresh);
    } on Exception catch (error) {
      if (mounted) setState(() => catalogError = errorMessage(error));
    } finally {
      if (mounted) setState(() => loadingCatalog = false);
    }
  }

  void chooseBuilding(int? value) {
    if (value == building) return;
    setState(() {
      building = value;
      facility = null;
      facilities = [];
      roomsError = null;
      loadingRooms = false;
      roomLoadGeneration++;
    });
    draftEdited();
    if (value != null) unawaited(loadRooms(value));
  }

  Future<void> loadRooms(int id, {bool refresh = false}) async {
    final generation = ++roomLoadGeneration;
    setState(() {
      loadingRooms = true;
      roomsError = null;
    });
    try {
      final rooms = await widget.api.getCatalog(
        '/facilities/?building=$id',
        refresh: refresh,
      );
      if (!mounted || building != id || generation != roomLoadGeneration) {
        return;
      }
      setState(() {
        facilities = rooms;
        if (!rooms.any((room) => room['id'] == facility)) facility = null;
      });
    } on Exception catch (error) {
      if (mounted && generation == roomLoadGeneration) {
        setState(() => roomsError = errorMessage(error));
      }
    } finally {
      if (mounted && generation == roomLoadGeneration) {
        setState(() => loadingRooms = false);
      }
    }
  }

  Future<void> saveDraft() {
    final data = <String, dynamic>{
      'title': title.text,
      'description': description.text,
      'caption': caption.text,
      'building': building,
      'facility': facility,
      'category': category,
      'submissionKey': submissionKey,
      'photo': photoName,
      'requestId': requestId,
      'reference': reference,
      'submitting': submitting,
      'picking': picking,
    };
    return store.save(data);
  }

  void draftEdited() {
    unawaited(
      saveDraft().then<void>(
        (_) {
          if (mounted && draftError != null) setState(() => draftError = null);
        },
        onError: (Object _, StackTrace _) {
          if (mounted) {
            setState(
              () => draftError = 'Could not save your draft on this device.',
            );
          }
        },
      ),
    );
  }

  Future<void> pickPhoto(ImageSource source) async {
    await runAction('Preparing photo…', () async {
      picking = true;
      try {
        await saveDraft();
        final selected = await picker.pickImage(
          source: source,
          maxWidth: 1600,
          maxHeight: 1600,
          imageQuality: 80,
          requestFullMetadata: false,
        );
        if (!mounted || selected == null) return;
        final previous = photo;
        final replacement = await store.savePhoto(selected);
        if (!mounted) return;
        setState(() => photo = replacement);
        picking = false;
        await saveDraft();
        await removeLocalPhoto(previous);
      } finally {
        if (mounted && picking) {
          picking = false;
          await saveDraft();
        }
      }
    });
  }

  Future<void> removePhoto() async {
    await runAction('Removing photo…', () async {
      final previous = photo;
      setState(() {
        photo = null;
        caption.clear();
      });
      await saveDraft();
      await removeLocalPhoto(previous);
    });
  }

  Future<void> removeLocalPhoto(File? file) async {
    if (file != null && await file.exists()) await file.delete();
  }

  Future<void> submit() async {
    if (!submitting && !validateCampusForm(formKey.currentState!)) return;
    await runAction('Submitting request…', () async {
      // Persist the key and exact request before making any network call.
      submitting = true;
      await saveDraft();
      final Map<String, dynamic> created;
      try {
        created = await widget.api.submitRequest({
          'title': title.text.trim(),
          'description': description.text.trim(),
          'facility': facility,
          'category': category,
        }, submissionKey);
      } on ApiRequestError catch (error) {
        if (error.statusCode == 400 && mounted) {
          submitting = false;
          unawaited(loadCatalog(refresh: true));
          await saveDraft();
        }
        rethrow;
      }
      if (!mounted) return;
      setState(() {
        requestId = created['id'] as int;
        reference = created['reference_number'] as String;
        submitting = false;
        if (photo != null) pendingAction = 'Uploading photo…';
      });
      await saveDraft();
      if (photo != null) await uploadPhoto();
      await finish();
    });
  }

  Future<void> uploadPhoto() async {
    final evidence = photo;
    if (evidence == null || !await evidence.exists()) {
      throw const FormatException(
        'The saved photo is unavailable. Return to requests to view your report.',
      );
    }
    await widget.api.uploadRequestPhoto(
      requestId!,
      path: evidence.path,
      key: evidence.uri.pathSegments.last.split('.').first,
      caption: caption.text.trim(),
    );
  }

  Future<void> finish() async {
    // Clear draft metadata after the server confirms the request (and photo, if sent).
    await store.clear();
    await removeLocalPhoto(photo);
    if (mounted) Navigator.pop(context, reference);
  }

  Future<void> runAction(String label, Future<void> Function() action) async {
    if (busy) return;
    setState(() {
      pendingAction = label;
      actionError = null;
    });
    try {
      await action();
    } on Exception catch (error) {
      if (mounted) setState(() => actionError = errorMessage(error));
    } finally {
      if (mounted) setState(() => pendingAction = null);
    }
  }

  String errorMessage(Exception error) => switch (error) {
    TimeoutException() =>
      'The connection timed out. Try again when you’re connected.',
    FileSystemException() =>
      'Could not access the saved draft or photo on this device.',
    FormatException(:final message) => message,
    _ => error.toString().replaceFirst('Exception: ', ''),
  };

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: Scaffold(
      appBar: AppBar(title: const Text('New request')),
      body: CampusContent(
        maxWidth: 480,
        child: loadingDraft
            ? const Center(
                child: CircularProgressIndicator(
                  semanticsLabel: 'Opening draft',
                ),
              )
            : draftLoadFailed
            ? Padding(
                padding: const EdgeInsets.all(16),
                child: RequestNotice(
                  title: 'Could not open the saved draft',
                  message: 'Try opening the draft again.',
                  isError: true,
                  action: OutlinedButton(
                    onPressed: restoreDraft,
                    child: const Text('Retry'),
                  ),
                ),
              )
            : Form(
                key: formKey,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (draftError != null)
                      RequestNotice(
                        title: 'Draft could not be saved',
                        message: draftError!,
                        isError: true,
                        action: OutlinedButton(
                          onPressed: draftEdited,
                          child: const Text('Retry save'),
                        ),
                      ),
                    if (reference != null) ...[
                      RequestNotice(
                        title: 'Request $reference saved',
                        message: photo == null
                            ? 'Your request is ready to track.'
                            : 'Your request is saved. You can finish sending the photo separately.',
                      ),
                      const SizedBox(height: 16),
                    ] else if (submitting) ...[
                      RequestNotice(
                        title: title.text,
                        message: 'This draft is saved. Retry to check whether the server received it.',
                      ),
                      const SizedBox(height: 16),
                    ] else
                      ...buildRequestFields(context),
                    ...buildEvidenceFields(context),
                    if (actionError != null) ...[
                      const SizedBox(height: 16),
                      RequestNotice(
                        title: reference == null
                            ? 'Could not complete the action'
                            : 'Could not finish sending the photo',
                        message: actionError!,
                        isError: true,
                      ),
                    ],
                    const SizedBox(height: 24),
                    if (busy)
                      FilledButton(onPressed: null, child: Text(pendingAction!))
                    else if (reference == null)
                      FilledButton(
                        onPressed:
                            submitting ||
                                (!loadingCatalog &&
                                    !loadingRooms &&
                                    catalogError == null &&
                                    roomsError == null &&
                                    facilities.isNotEmpty &&
                                    categories.isNotEmpty)
                            ? submit
                            : null,
                        child: Text(
                          submitting ? 'Retry submission' : 'Submit request',
                        ),
                      )
                    else ...[
                      if (photo != null)
                        FilledButton(
                          onPressed: () =>
                              runAction('Uploading photo…', () async {
                                await uploadPhoto();
                                await finish();
                              }),
                          child: const Text('Retry photo upload'),
                        ),
                      OutlinedButton(
                        onPressed: () => runAction('Finishing…', finish),
                        child: Text(
                          photo == null ? 'Done' : 'Return to requests',
                        ),
                      ),
                    ],
                  ],
                ),
              ),
      ),
    ),
  );

  List<Widget> buildRequestFields(BuildContext context) => [
    Text(
      'Location and category',
      style: Theme.of(context).textTheme.titleMedium,
    ),
    const SizedBox(height: 12),
    if (loadingCatalog)
      const LinearProgressIndicator(
        semanticsLabel: 'Loading buildings and categories',
      ),
    if (catalogError != null ||
        (!loadingCatalog && (buildings.isEmpty || categories.isEmpty)))
      RequestNotice(
        title: 'Request options unavailable',
        message: catalogError ?? 'An active building and category are required before you can submit.',
        isError: catalogError != null,
        action: OutlinedButton(
          onPressed: () => loadCatalog(refresh: true),
          child: const Text('Retry'),
        ),
      ),
    const SizedBox(height: 12),
    DropdownButtonFormField<int>(
      initialValue: building,
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'Building'),
      items: [
        for (final item in buildings)
          DropdownMenuItem(
            value: item['id'] as int,
            child: Text(
              item['name'] as String,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      validator: (value) => value == null ? 'Select a building' : null,
      onChanged: editing && !loadingCatalog && catalogError == null
          ? chooseBuilding
          : null,
    ),
    const SizedBox(height: 16),
    if (loadingRooms)
      const LinearProgressIndicator(
        semanticsLabel: 'Loading facilities in this building',
      ),
    if (roomsError case final String message)
      RequestNotice(
        title: 'Could not load facilities',
        message: message,
        isError: true,
        action: OutlinedButton(
          onPressed: () => loadRooms(building!, refresh: true),
          child: const Text('Retry facilities'),
        ),
      )
    else if (building != null &&
        !loadingCatalog &&
        !loadingRooms &&
        facilities.isEmpty)
      const Text(
        'No active facilities in this building. Choose another building.',
      ),
    DropdownButtonFormField<int>(
      key: ValueKey(building),
      initialValue: facility,
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'Facility'),
      items: [
        for (final item in facilities)
          DropdownMenuItem(
            value: item['id'] as int,
            child: Text(roomLabel(item), overflow: TextOverflow.ellipsis),
          ),
      ],
      validator: (value) => value == null ? 'Select a facility' : null,
      onChanged:
          editing &&
              !loadingCatalog &&
              !loadingRooms &&
              roomsError == null &&
              facilities.isNotEmpty
          ? (value) {
              facility = value;
              draftEdited();
            }
          : null,
    ),
    const SizedBox(height: 16),
    DropdownButtonFormField<int>(
      initialValue: category,
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'Category'),
      items: [
        for (final item in categories)
          DropdownMenuItem(
            value: item['id'] as int,
            child: Text(
              item['name'] as String,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      validator: (value) => value == null ? 'Select a category' : null,
      onChanged: editing && !loadingCatalog && catalogError == null
          ? (value) {
              category = value;
              draftEdited();
            }
          : null,
    ),
    const SizedBox(height: 24),
    Text('Issue details', style: Theme.of(context).textTheme.titleMedium),
    const SizedBox(height: 12),
    TextFormField(
      controller: title,
      readOnly: !editing,
      maxLength: 200,
      textInputAction: TextInputAction.next,
      onChanged: (_) => draftEdited(),
      validator: (value) =>
          value!.trim().isEmpty ? 'Enter an issue title' : null,
      decoration: const InputDecoration(labelText: 'Issue title'),
    ),
    const SizedBox(height: 16),
    TextFormField(
      controller: description,
      readOnly: !editing,
      minLines: 3,
      maxLines: 5,
      onChanged: (_) => draftEdited(),
      validator: (value) => value!.trim().isEmpty ? 'Describe the issue' : null,
      decoration: const InputDecoration(labelText: 'Description'),
    ),
  ];

  String roomLabel(dynamic item) {
    final name = item['name'] as String;
    final code = item['code'] as String?;
    return code == null || code.isEmpty ? name : '$code · $name';
  }

  List<Widget> buildEvidenceFields(BuildContext context) => [
    if (reference == null || photo != null) ...[
      const SizedBox(height: 24),
      Text(
        'Photo evidence (optional)',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 8),
      if (photo == null)
        const Text('Add a photo of the issue. JPEG or PNG, up to 5 MB.'),
      if (photo case final File evidence) ...[
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.file(
            evidence,
            height: 180,
            width: double.infinity,
            fit: BoxFit.contain,
            cacheWidth: 720,
            semanticLabel: 'Selected evidence photo',
            errorBuilder: (_, _, _) => const Text('Photo preview unavailable.'),
          ),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: caption,
          readOnly: !editing,
          maxLength: 255,
          onChanged: (_) => draftEdited(),
          decoration: const InputDecoration(labelText: 'Caption (optional)'),
        ),
      ],
      if (requestId == null && !submitting)
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (Platform.isAndroid || Platform.isIOS)
              OutlinedButton.icon(
                onPressed: editing ? () => pickPhoto(ImageSource.camera) : null,
                icon: const Icon(Icons.photo_camera_outlined),
                label: const Text('Take photo'),
              ),
            OutlinedButton.icon(
              onPressed: editing ? () => pickPhoto(ImageSource.gallery) : null,
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('Choose photo'),
            ),
            if (photo != null)
              TextButton(
                onPressed: editing ? removePhoto : null,
                child: const Text('Remove photo'),
              ),
          ],
        ),
    ],
  ];
}
