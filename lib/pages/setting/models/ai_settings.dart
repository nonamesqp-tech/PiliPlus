import 'package:PiliPlus/http/ai_custom.dart';
import 'package:PiliPlus/pages/setting/models/model.dart';
import 'package:PiliPlus/pages/setting/widgets/select_dialog.dart';
import 'package:PiliPlus/services/ai_summary/ai_summary_model.dart'
    show kDefaultSummaryPrompt;
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

/// AI 设置分组，供 setting_type.dart / view.dart 集成。
List<SettingsModel> get aiSettings => [
  NormalModel(
    title: '总结来源',
    subtitle: '默认拉取 B 站官方总结，可改为总是用自定义 AI',
    leading: const Icon(Icons.source_outlined),
    getSubtitle: () => Pref.aiSummarySource == 'custom'
        ? '总是用自定义 AI 总结'
        : 'B站官方总结（不支持时自动用自定义 AI）',
    onTap: _showSourceDialog,
  ),
  NormalModel(
    title: '总结提示词',
    subtitle: '自定义 AI 总结使用的提示词，可恢复默认',
    leading: const Icon(Icons.edit_note_outlined),
    getSubtitle: () => Pref.aiPrompt.trim().isEmpty
        ? '默认提示词（点击查看/自定义）'
        : '自定义（点击编辑）',
    onTap: _showPromptDialog,
  ),
  NormalModel(
    title: 'API 地址',
    leading: const Icon(Icons.link_outlined),
    getSubtitle: () =>
        Pref.aiApiBaseUrl.isEmpty ? '未设置（点击填写）' : Pref.aiApiBaseUrl,
    onTap: (context, setState) => _showTextDialog(
      context,
      'API 地址',
      Pref.aiApiBaseUrl,
      (value) async {
        await GStorage.setting.put(SettingBoxKey.aiApiBaseUrl, value);
        setState();
      },
    ),
  ),
  NormalModel(
    title: 'API Key',
    leading: const Icon(Icons.key_outlined),
    getSubtitle: () {
      final key = Pref.aiApiKey;
      if (key.isEmpty) return '未设置';
      final tail = key.length > 4 ? key.substring(key.length - 4) : key;
      return '••••••$tail';
    },
    onTap: (context, setState) => _showTextDialog(
      context,
      'API Key',
      Pref.aiApiKey,
      (value) async {
        await GStorage.setting.put(SettingBoxKey.aiApiKey, value);
        setState();
      },
      obscure: true,
    ),
  ),
  NormalModel(
    title: '模型名',
    leading: const Icon(Icons.memory_outlined),
    getSubtitle: () => Pref.aiModel,
    onTap: _showModelDialog,
  ),
  SwitchModel(
    title: '悬浮球开关',
    subtitle: '在播放页显示可拖动的 AI 悬浮球',
    leading: const Icon(Icons.radio_button_checked_outlined),
    setKey: SettingBoxKey.orbEnabled,
    defaultVal: Pref.orbEnabled,
  ),
  SwitchModel(
    title: '悬浮球闲置透明',
    subtitle: '闲置一段时间后自动变半透明',
    leading: const Icon(Icons.opacity_outlined),
    setKey: SettingBoxKey.orbAutoHide,
    defaultVal: Pref.orbAutoHide,
  ),
];

/// 总结提示词编辑：空值=默认提示词；「恢复默认」删除自定义值。
Future<void> _showPromptDialog(
  BuildContext context,
  VoidCallback setState,
) async {
  final controller = TextEditingController(
    text: Pref.aiPrompt.trim().isEmpty
        ? kDefaultSummaryPrompt
        : Pref.aiPrompt,
  );
  final result = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      clipBehavior: Clip.hardEdge,
      title: const Text('总结提示词'),
      content: SizedBox(
        width: 420,
        child: TextField(
          controller: controller,
          minLines: 4,
          maxLines: 10,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            hintText: '请输入总结提示词',
            helperText: '用于自定义 AI 总结的 system prompt；恢复默认可一键回到内置提示词',
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Get.back(result: '__reset__'),
          child: Text(
            '恢复默认',
            style: TextStyle(color: ColorScheme.of(context).outline),
          ),
        ),
        TextButton(
          onPressed: Get.back,
          child: Text(
            '取消',
            style: TextStyle(color: ColorScheme.of(context).outline),
          ),
        ),
        TextButton(
          onPressed: () => Get.back(result: controller.text.trim()),
          child: const Text('保存'),
        ),
      ],
    ),
  );
  controller.dispose();
  if (result == null) return;
  if (result == '__reset__') {
    await GStorage.setting.delete(SettingBoxKey.aiPrompt);
    SmartDialog.showToast('已恢复默认提示词');
  } else {
    await GStorage.setting.put(SettingBoxKey.aiPrompt, result);
    SmartDialog.showToast('已保存');
  }
  setState();
}

/// 总结来源偏好：B 站官方总结（默认，不支持时自动用自定义 AI）/ 总是自定义 AI。
Future<void> _showSourceDialog(
  BuildContext context,
  VoidCallback setState,
) async {
  final values = <(String, String)>[
    ('bili', 'B站官方总结（不支持时自动用自定义 AI）'),
    ('custom', '总是用自定义 AI 总结'),
  ];
  final selected = await showDialog<String>(
    context: context,
    builder: (_) => SelectDialog<String>(
      value: Pref.aiSummarySource,
      values: values,
      title: '总结来源',
    ),
  );
  if (selected == null) return;
  await GStorage.setting.put(SettingBoxKey.aiSummarySource, selected);
  setState();
}

/// 模型名：先尝试从 API 拉取模型列表供选择，失败或空列表时回退手动输入。
Future<void> _showModelDialog(
  BuildContext context,
  VoidCallback setState,
) async {
  SmartDialog.showLoading();
  List<String> models;
  try {
    models = await AiCustomClient.fetchModels();
  } catch (_) {
    SmartDialog.showToast('获取模型列表失败，请手动输入');
    if (!context.mounted) return;
    _showTextDialog(
      context,
      '模型名',
      Pref.aiModel,
      (value) async {
        await GStorage.setting.put(SettingBoxKey.aiModel, value);
        setState();
      },
    );
    return;
  } finally {
    SmartDialog.dismiss(status: SmartStatus.loading);
  }

  if (!context.mounted) return;
  if (models.isEmpty) {
    SmartDialog.showToast('获取模型列表失败，请手动输入');
    _showTextDialog(
      context,
      '模型名',
      Pref.aiModel,
      (value) async {
        await GStorage.setting.put(SettingBoxKey.aiModel, value);
        setState();
      },
    );
    return;
  }

  final values = <(String, String)>[
    for (final m in models) (m, m),
    ('__manual__', '手动输入…'),
  ];
  final selected = await showDialog<String>(
    context: context,
    builder: (_) => SelectDialog<String>(
      value: Pref.aiModel,
      values: values,
      title: '模型名',
    ),
  );
  if (selected == null) return;
  if (selected == '__manual__') {
    if (!context.mounted) return;
    _showTextDialog(
      context,
      '模型名',
      Pref.aiModel,
      (value) async {
        await GStorage.setting.put(SettingBoxKey.aiModel, value);
        setState();
      },
    );
    return;
  }
  await GStorage.setting.put(SettingBoxKey.aiModel, selected);
  setState();
}

/// 通用文本输入对话框；保存成功后回调 [onSave] 并刷新设置项。
/// 当前项目使用的 GetX fork 没有 Get.dialog，沿用项目内 showDialog + Get.back 写法。
Future<void> _showTextDialog(
  BuildContext context,
  String title,
  String initial,
  ValueChanged<String> onSave, {
  bool obscure = false,
}) async {
  final controller = TextEditingController(text: initial);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      clipBehavior: Clip.hardEdge,
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        obscureText: obscure,
        minLines: 1,
        maxLines: obscure ? 1 : 3,
        decoration: InputDecoration(
          border: const OutlineInputBorder(),
          hintText: '请输入$title',
        ),
        onSubmitted: (_) => Get.back(result: true),
      ),
      actions: [
        TextButton(
          onPressed: Get.back,
          child: Text(
            '取消',
            style: TextStyle(color: ColorScheme.of(context).outline),
          ),
        ),
        TextButton(
          onPressed: () => Get.back(result: true),
          child: const Text('保存'),
        ),
      ],
    ),
  );
  final value = controller.text.trim();
  controller.dispose();
  if (confirmed != true) return;
  onSave(value);
  SmartDialog.showToast('已保存');
}
