import 'package:PiliPlus/utils/extension/num_ext.dart';
import 'package:material_ui/material_ui.dart';

class SliderDialog extends StatefulWidget {
  const SliderDialog({
    super.key,
    required this.value,
    required this.title,
    required this.min,
    required this.max,
    this.divisions,
    this.suffix = '',
    this.precise = 1,
    this.presets,
  });

  final double value;
  final Widget title;
  final double min;
  final double max;
  final int? divisions;
  final String suffix;
  final int precise;

  /// 快捷档位，点了直接跳到该值
  final List<double>? presets;

  @override
  State<SliderDialog> createState() => _SliderDialogState();
}

class _SliderDialogState extends State<SliderDialog> {
  late double _tempValue;

  @override
  void initState() {
    super.initState();
    _tempValue = widget.value;
  }

  @override
  Widget build(BuildContext context) {
    final presets = widget.presets;
    return AlertDialog(
      title: widget.title,
      contentPadding: const EdgeInsets.only(top: 20, left: 8, right: 8, bottom: 8),
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 40,
              child: Slider(
                value: _tempValue,
                min: widget.min,
                max: widget.max,
                divisions: widget.divisions,
                label:
                    '${_tempValue.toStringAsFixed(widget.precise)}${widget.suffix}',
                onChanged: (double value) {
                  setState(() {
                    _tempValue = value.toPrecision(widget.precise);
                  });
                },
              ),
            ),
            if (presets != null && presets.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 2),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 4,
                  runSpacing: 4,
                  children: presets
                      .map(
                        (e) => ChoiceChip(
                          label: Text(
                            '${e.toStringAsFixed(widget.precise)}${widget.suffix}',
                          ),
                          selected: (_tempValue - e).abs() < 0.001,
                          visualDensity: VisualDensity.compact,
                          labelStyle: const TextStyle(fontSize: 12),
                          onSelected: (_) {
                            setState(() {
                              _tempValue = e.toPrecision(widget.precise);
                            });
                          },
                        ),
                      )
                      .toList(),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: Navigator.of(context).pop,
          child: Text(
            '取消',
            style: TextStyle(color: Theme.of(context).colorScheme.outline),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _tempValue),
          child: const Text('确定'),
        ),
      ],
    );
  }
}
