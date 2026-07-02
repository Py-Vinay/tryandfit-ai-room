import 'package:flutter/material.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';

/// One labeled input row used on the "Describe your outfit" screen —
/// an icon + category name above a translucent violet-sheen text field.
///
/// Deliberately stateless/dumb: it just renders and reports text changes
/// via [onChanged]. The screen above owns the actual category->text map
/// and decides what counts as "filled" for the generate button.
class CategoryInputField extends StatefulWidget {
  const CategoryInputField({
    super.key,
    required this.icon,
    required this.categoryName,
    required this.placeholder,
    required this.onChanged,
  });

  final String icon;
  final String categoryName;
  final String placeholder;
  final ValueChanged<String> onChanged;

  @override
  State<CategoryInputField> createState() => _CategoryInputFieldState();
}

class _CategoryInputFieldState extends State<CategoryInputField> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  bool _isFocused = false;
  bool _hasText = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(() {
      setState(() => _isFocused = _focusNode.hasFocus);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.accentSurface,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Text(widget.icon, style: const TextStyle(fontSize: 13)),
              ),
              const SizedBox(width: AppSpacing.sm),
              // Deliberately the larger, bolder element in this row —
              // see AppTheme.categoryLabel for why.
              Text(widget.categoryName, style: AppTheme.categoryLabel),
              if (_hasText) ...[
                const SizedBox(width: AppSpacing.xs),
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: AppColors.success,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          AnimatedContainer(
            duration: AppDurations.fast,
            decoration: _isFocused
                ? AppTheme.outfitDescribeInputDecorationFocused
                : AppTheme.outfitDescribeInputDecoration,
            child: TextField(
              controller: _controller,
              focusNode: _focusNode,
              style: AppTheme.inputText,
              cursorColor: AppColors.accentLavender,
              decoration: InputDecoration(
                isDense: true,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.md,
                ),
                hintText: widget.placeholder,
                hintStyle: AppTheme.inputHint,
              ),
              onChanged: (value) {
                final hasText = value.trim().isNotEmpty;
                if (hasText != _hasText) {
                  setState(() => _hasText = hasText);
                }
                widget.onChanged(value);
              },
            ),
          ),
        ],
      ),
    );
  }
}
