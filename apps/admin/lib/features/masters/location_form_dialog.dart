import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/shared.dart';
import 'masters_models.dart';
import 'masters_repository.dart';

/// Add or edit one district, taluk, gram panchayat or village. Pops `true`
/// after a successful save.
class LocationFormDialog extends ConsumerStatefulWidget {
  /// Creates the dialog. Pass [row] to edit; otherwise a new record of
  /// [level] is added under [parentId], or under a parent picked in the
  /// form when [parentId] is null.
  const LocationFormDialog({
    super.key,
    required this.level,
    this.row,
    this.parentId,
    this.parentLabel,
  });

  /// Which kind of place.
  final LocationLevel level;

  /// The record to edit; null adds one.
  final LocationRow? row;

  /// Parent of the new record, when the list is already narrowed to it.
  final String? parentId;

  /// Name of that parent.
  final String? parentLabel;

  @override
  ConsumerState<LocationFormDialog> createState() => _LocationFormDialogState();
}

class _LocationFormDialogState extends ConsumerState<LocationFormDialog> {
  late final TextEditingController _name = TextEditingController(
    text: widget.row?.name,
  );
  late final TextEditingController _code = TextEditingController(
    text: widget.row?.code,
  );
  late final TextEditingController _pincode = TextEditingController(
    text: widget.row?.pincode,
  );
  late final TextEditingController _order = TextEditingController(
    text: '${widget.row?.sortOrder ?? 0}',
  );
  late final FormSubmitController _form = FormSubmitController(
    fields: <String>{
      'name',
      'code',
      'pincode',
      'sortOrder',
      'parent',
      ?widget.level.parentKey,
    },
  );

  // Picked ancestors when the form chooses the parent itself.
  final Map<LocationLevel, String?> _picked = <LocationLevel, String?>{};

  LocationLevel get _level => widget.level;
  bool get _isNew => widget.row == null;
  bool get _pickParent =>
      _isNew && widget.parentId == null && _level.parent != null;

  /// A district or taluk code is frozen once families have IDs with it.
  bool get _codeFrozen =>
      !_isNew && _level.codeRequired && widget.row!.families > 0;

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    _pincode.dispose();
    _order.dispose();
    _form.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    _form.clearAll();
    final String name = _name.text.trim();
    final String code = _code.text.trim().toUpperCase();
    final String pin = _pincode.text.trim();
    final int? order = int.tryParse(
      _order.text.trim().isEmpty ? '0' : _order.text.trim(),
    );
    final String? parentId = _pickParent
        ? _picked[_level.parent!]
        : widget.parentId;

    if (name.length < 2) {
      _form.setFieldError('name', 'Enter the ${_level.singular} name.');
    }
    if (_level.codeRequired && !RegExp(r'^[A-Z0-9]{2,6}$').hasMatch(code)) {
      _form.setFieldError('code', 'Use 2 to 6 capital letters or digits.');
    }
    if (_level == LocationLevel.village &&
        pin.isNotEmpty &&
        !RegExp(r'^[1-9]\d{5}$').hasMatch(pin)) {
      _form.setFieldError('pincode', 'Use a 6-digit PIN code.');
    }
    if (order == null) {
      _form.setFieldError('sortOrder', 'Enter a whole number.');
    }
    if (_isNew && _level.parent != null && parentId == null) {
      _form.setFieldError('parent', 'Select a ${_level.parent!.singular}.');
    }
    if (_form.hasErrors) return;

    final MastersRepository repo = ref.read(mastersRepositoryProvider);
    final bool ok = await _form.run(
      () => _isNew
          ? repo.createLocation(
              _level,
              parentId: parentId,
              name: name,
              code: code,
              pincode: pin,
              sortOrder: order!,
            )
          : repo.updateLocation(
              _level,
              widget.row!.id,
              name: name,
              code: code,
              pincode: pin,
              sortOrder: order!,
              isActive: widget.row!.isActive,
            ),
    );
    if (!ok || !mounted) return;
    showAdminMessage(context, '${_level.title} ${_isNew ? 'added' : 'saved'}');
    Navigator.of(context).pop(true);
  }

  Widget _picker(LocationLevel level) {
    final LocationLevel? above = level.parent;
    final String? aboveId = above == null ? null : _picked[above];
    final bool ready = above == null || aboveId != null;
    final AsyncValue<List<LocationRow>>? rows = ready
        ? ref.watch(locationChoicesProvider((level, aboveId)))
        : null;
    final bool isDirectParent = level == _level.parent;
    final String? error = isDirectParent
        ? (_form['parent'] ?? _form[_level.parentKey!])
        : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: DmstSpacing.md),
      child: DmstDropdown<String>(
        label: level.title,
        required: true,
        hint: !ready
            ? 'Select a ${above.singular} first'
            : rows!.isLoading
            ? 'Loading ${level.plural}'
            : rows.hasError
            ? 'Could not load ${level.plural}'
            : (rows.valueOrNull ?? const <LocationRow>[]).isEmpty
            ? 'No ${level.plural} here yet'
            : 'Select ${level.singular}',
        enabled: ready && !_form.submitting,
        errorText: error,
        items: <DmstOption<String>>[
          for (final LocationRow r
              in rows?.valueOrNull ?? const <LocationRow>[])
            DmstOption<String>(value: r.id, label: r.name),
        ],
        value: _picked[level],
        onChanged: (String? v) => setState(() {
          _picked[level] = v;
          // A new choice clears the levels below it.
          for (LocationLevel? l = level.child; l != null; l = l.child) {
            _picked[l] = null;
          }
          _form.clear('parent');
        }),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final LocationLevel? parent = _level.parent;
    final String? fixedParent = _isNew
        ? widget.parentLabel
        : (widget.row!.within.isEmpty ? null : widget.row!.within);

    return ListenableBuilder(
      listenable: _form,
      builder: (BuildContext context, _) => DmstDialog(
        title: '${_isNew ? 'Add' : 'Edit'} ${_level.singular}',
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (_form.message != null) ...<Widget>[
              AdminInlineError(_form.message),
              const SizedBox(height: DmstSpacing.md),
            ],
            if (_pickParent)
              for (final LocationLevel l in LocationLevel.values.take(
                _level.index,
              ))
                _picker(l)
            else if (parent != null && fixedParent != null)
              Padding(
                padding: const EdgeInsets.only(bottom: DmstSpacing.md),
                child: Text(
                  '${parent.title}: $fixedParent',
                  style: DmstTypography.body.copyWith(color: t.textSecondary),
                ),
              ),
            DmstTextField(
              controller: _name,
              label: '${_level.title} name',
              required: true,
              autofocus: !_pickParent,
              maxLength: 100,
              enabled: !_form.submitting,
              errorText: _form['name'],
              onChanged: (_) => _form.clear('name'),
            ),
            const SizedBox(height: DmstSpacing.md),
            if (_level.codeRequired) ...<Widget>[
              DmstTextField(
                controller: _code,
                label: 'Code',
                required: true,
                readOnly: _codeFrozen,
                hint: _level == LocationLevel.district ? 'MYS' : 'HNS',
                helperText: _codeFrozen
                    ? 'Part of Family IDs already issued, so it cannot change.'
                    : '2 to 6 capital letters or digits. It becomes part of '
                          'Family IDs and is fixed once the first family is '
                          'registered here.',
                textCapitalization: TextCapitalization.characters,
                inputFormatters: <TextInputFormatter>[
                  LengthLimitingTextInputFormatter(6),
                ],
                enabled: !_form.submitting,
                errorText: _form['code'],
                onChanged: (_) => _form.clear('code'),
              ),
              const SizedBox(height: DmstSpacing.md),
            ],
            if (_level == LocationLevel.gramPanchayat) ...<Widget>[
              DmstTextField(
                controller: _code,
                label: 'Code',
                optional: true,
                helperText: 'Your own reference, up to 10 characters.',
                inputFormatters: <TextInputFormatter>[
                  LengthLimitingTextInputFormatter(10),
                ],
                enabled: !_form.submitting,
                errorText: _form['code'],
                onChanged: (_) => _form.clear('code'),
              ),
              const SizedBox(height: DmstSpacing.md),
            ],
            if (_level == LocationLevel.village) ...<Widget>[
              DmstTextField(
                controller: _pincode,
                label: 'PIN code',
                optional: true,
                keyboardType: TextInputType.number,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                enabled: !_form.submitting,
                errorText: _form['pincode'],
                onChanged: (_) => _form.clear('pincode'),
              ),
              const SizedBox(height: DmstSpacing.md),
            ],
            DmstTextField(
              controller: _order,
              label: 'Position in lists',
              helperText:
                  'Lower numbers come first. Places with the same number '
                  'are listed by name.',
              keyboardType: const TextInputType.numberWithOptions(signed: true),
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.allow(RegExp(r'[-0-9]')),
                LengthLimitingTextInputFormatter(6),
              ],
              enabled: !_form.submitting,
              errorText: _form['sortOrder'],
              onChanged: (_) => _form.clear('sortOrder'),
              onSubmitted: (_) => _save(),
            ),
          ],
        ),
        actions: <Widget>[
          DmstButton.text(
            label: 'Cancel',
            onPressed: _form.submitting
                ? null
                : () => Navigator.of(context).pop(false),
          ),
          DmstButton(
            label: _isNew
                ? 'Add ${_level.singular}'
                : 'Save ${_level.singular}',
            size: DmstButtonSize.md,
            loading: _form.submitting,
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}
