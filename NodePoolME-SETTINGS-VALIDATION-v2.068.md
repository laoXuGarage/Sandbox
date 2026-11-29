# NodePoolME v2.068 验收修正报告｜Settings Value Validation

- 版本：**v2.068**
- 源码提交：`528068871d3d8b71386f981bbb2c44b8bc026bab`
- 基线：v2.067（`bdf5dbae6b410a292279d9b4388018850e96ce94`）
- 范围：只补齐配置读取校验，不改算法、默认值、三级恢复和数据边界

## 一、修改位置

### `backend/settings_center/service.py`

- 新增 `SettingValidationError`，类型错误统一携带 `code` 与中文 `message`。
- 将完整类型校验集中到 `_coerce()`，读取和写入共用同一套规则。
- `effective_value()` 对非法数据库值捕获后回退到 catalog 注册默认。
- `parse_value()` 与 `write_values()` 共用同一校验；写入前先规范化并拒绝非法值。
- `management.py` 删除本地重复校验实现，改为调用 `service.parse_value()`，只负责把校验异常转换成原有管理 API 错误码。

### 各类型规则

| 类型 | 规则 |
|---|---|
| `url` | 仅允许 `http://` 或 `https://`；执行字段 `max_length`；拒绝控制字符 |
| `time` | 严格 `HH:MM` 两位；`24` 点只允许 `24:00` |
| `timezone` | 必须属于 catalog 允许选项，并通过 `ZoneInfo` 校验 |
| `http_status` | 支持单码、范围和逗号列表；范围限 100–599，起始不得大于结束 |
| `text` | 执行 `max_length`；拒绝换行与控制字符 |
| `list` | 支持列表、JSON 数组或逗号文本；拒绝 JSON 对象；最多 100 项、单项最多 30 字符；拒绝对象/数组作为单项 |
| `bool/int/float/enum` | 保持严格类型、有限数、整数、范围和选项校验 |

读取非法值不会进入调度器、测速窗口或业务检测；合法自定义值保持原样。catalog 默认值未改动。

## 二、专项测试

新增 `tests/test_settings_validation_v2068.py`，直接向 settings 表写入非法值并通过统一服务读取，覆盖：

- 非法 URL 回退默认。
- 非法时间 `25:00 / 24:01` 回退默认。
- 非法时区 `Mars/Base` 回退默认。
- 非法 HTTP 状态码 `99,200-700`、`500-400` 回退默认。
- 超长文本与含控制字符文本回退默认。
- 非法 JSON 数组、JSON 对象回退默认。
- JSON 对象在写入端被明确拒绝。
- list 超过 100 项、单项超过 30 字符被拒绝。
- 合法自定义 URL、时间、时区、状态码、文本和列表可正常读取与写入。
- 管理 API 与 `parse_value()` 对同一非法值给出一致拒绝。

原有单参数、模块、全局恢复测试继续通过。

## 三、验证结果

| 项目 | 结果 |
|---|---|
| 全量后端测试 | **619 passed, 1 skipped** |
| v2.068 专项 | **4 passed** |
| 设置中心 v2.067 专项 | 7 passed |
| P7.3 设置管理回归 | 8 passed |
| 前端生产构建 | `vite build` 成功 |
| `git diff --check` | 通过 |

## 四、修改文件

- `backend/config.py`（版本号升至 2.068）
- `backend/settings_center/service.py`
- `backend/settings_center/management.py`
- `tests/test_settings_validation_v2068.py`

## 五、Git、CI 与 Release

- 源码提交：`528068871d3d8b71386f981bbb2c44b8bc026bab`
- Tag：`v2.068`
- main CI：https://github.com/laoXuHome/NodePoolME/actions/runs/46256965549（success）
- Tag CI：https://github.com/laoXuHome/NodePoolME/actions/runs/46257201202（success）
- Release：https://github.com/laoXuHome/NodePoolME/releases/tag/v2.068
- 离线包：`nodepoolme-v2.068-offline-amd64.tar.gz`（linux/amd64，88,784,135 bytes）
- SHA256：`dff1d7002b29b96d88c4ba1e5db5ce18300044bbbdc49a096228cd3d83a1f4ee`
- 校验文件：https://github.com/laoXuHome/NodePoolME/releases/download/v2.068/nodepoolme-v2.068-sha256sums.txt

## 六、停止点

修正完成，仍停留在第二批验收点，未进入第三批。
