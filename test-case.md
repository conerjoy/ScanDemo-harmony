## 组件测试用例

***

### 功能测试用例

|          名称           | 通过 | 备注 |
|:---------------------:|:--:|:--|
|       单码识别-识别成功       | 是  | |
|       多码识别-识别成功       | 是  | |
|      多码识别-多码标志位置      | 是  | |
|       单码/多码亮度分析       | 是  | |
|    手指撑开缩小控制镜头缩放倍数     | 是  | |
| 单码多码跳转页面/切到后台，切回-恢复扫码 | 是  | 2026-12-31 修复切页后相机被上一页释放回调拆掉的问题，真机来回切 4~5 轮回归通过 |
|       相册扫码-识别成功       | 是  | |
|      网络二维码-识别成功       | 是  | |
|      闪光灯-开启关闭成功       | 是  | |
| 单码多码自定义组件大小-显示成功，扫码成功 | 待真机 | 代码链路已走查：XComponent 尺寸跟随外部布局（onSizeChange 自适应）；多码标志点位置换算以 defaultWidth/defaultHeight 为坐标系，组件宽高比与之不符时标志点会偏移。复现步骤见下 |
|       单码/多码沉浸式        | 待真机 | 代码链路已走查：根容器 expandSafeArea(safeAreaType, safeAreaEdge)，可见回调已兼容安全区下比例达不到 1 的场景。复现步骤见下 |
| 多次扫码（持续时间三分钟、扫码次数50次） | 是  | |

### 页面切换与图片扫码回归用例（2026-12-31 新增）

|                 名称                 | 通过 |
|:----------------------------------:|:--:|
|   单码↔多码来回切 4~5 轮，两页相机均正常    | 是（真机） |
|     返回扫码页后识别到码，继续扫码正常      | 是（真机） |
|  网络图片/PixelMap 连点 2 次，两次结果都返回且互不交错   | 待真机 |
|      识码失败后紧接正常图，仍能识别成功       | 待真机 |
|       scanPixelMap 连点 2 次        | 待真机 |

***

### API测试用例

#### Scanner 属性

|            属性            |         用例         |              预期              |
|:------------------------:|:------------------:|:----------------------------:|
|    defaultWidth/Height    | 传 720/1280（比例贴近组件实际宽高比） | 预览不变形，扫码结果位置换算正确 |
|        albumsShow         |        false        |      相册按钮隐藏，其余功能正常       |
| albumsIcon/Size/Text/TextSize/TextColor |      自定义值       |       图标与文案按传入值显示       |
|         lightShow         |        false        |       手电筒按钮隐藏       |
| lightCloseIcon/lightOpenIcon/lightIconSize/lightOpenText/lightCloseText/lightTextSize/lightTextColor |      自定义值       |      开/关两种状态各自生效       |
|         tipsShow          |        false        |        提示词隐藏        |
|    tips/TextColor/TextSize/TopMargin     |      自定义值       |       提示词按传入值显示       |
|         maskColor         |   Color.Transparent   |       蒙层透明，预览完整可见       |
|        scannerSize        |       200 / 320       |   扫码框尺寸变化，框内识别区域随之变化   |
|  cornerLineShow/Width/Length/Color  |     false / 自定义      |       四个角显隐与样式生效       |
|        scanTopMargin       |       50 / 200       |      扫码框位置上移 / 下移      |
|  scanLineShow/Width/Length/Color/AnimTime  |     false / 自定义      |    扫描线显隐、样式与动画速度生效    |
|      scanIntervalTime      |       500 / 2000       |       识别间隔节奏变化       |
|      disableCheckArea      |        true        |    扫码框外的二维码也能识别回调    |
|         areaOffset         |        50 / 200       |      框内判定边界随偏移量变化      |
|         onceScan          |        true        |   识别一次后不再连续回调（页面应关闭）   |
|         scanTypes         |     [QR_CODE]      |   仅二维码回调，条形码不识别   |
|    safeAreaType/Edge      |    默认 / 空数组对照      |   沉浸式效果对比，见下方复现步骤   |
| luminanceListener + luminanceAnalyzerInterval |   传入监听 / 不传   |   传入则按间隔回调亮度，不传不检测   |
|  onCameraGrant/onCameraReject  |    首次授权 / 拒绝权限    |       各自回调触发       |

#### ScannerController 控制器

|      方法      |         用例         |         预期         |
|:------------:|:------------------:|:------------------:|
| openLight/closeLight |    依次调用    |    闪光灯开关状态切换    |
|  toggleLight  |    连续调用    |    状态随调用翻转    |
| getLightStatus |   开灯后调用    |     返回 true     |
| setZoom/getZoom |  setZoom(2) 后查询  |  预览放大，getZoom 返回约 2  |
|   pickPhoto   |    调用后选图    |   拉起图库，选中图识别并回调   |
|  releaseScan  |    调用后观察    |    相机停止、画面停更    |
|   startScan   |  释放后再调用    |    相机重新启动    |
|     rescan     |  识别一次后调用    |    继续下一轮扫码    |
| scanUri/scanUrl/scanPixelMap |    分别传入    |  结果回调到 Scanner 的 onScanResult  |

#### ProScanner 属性-多码识别

|            属性            |         用例         |              预期              |
|:------------------------:|:------------------:|:----------------------------:|
|    defaultWidth/Height    |   与组件宽高比不符的值   |    预览不变形，但多码标志点位置偏移（换算坐标系）    |
| pointViewSize/Color/BorderWidth/BorderColor |      自定义值       |       多码标志点样式生效       |
|    pointIcon/pointIconSize     |      自定义图片       |      标志点图片与大小生效      |
| pointViewLeftOffset/TopOffset |       0 / 50       |       标志点相对码位置的偏移       |
|         pointView         |   传入自定义 Builder   |    完全替换默认标志点 UI    |
|         onceScan          |        true        |    识别一次后停止（页面应关闭）    |
|    onFindMultipleCode     |     同屏多个码     |    回调返回码数量与结果数组    |
| 其余（albumsShow/light*/scanTypes/safeArea*/luminance*/controller/onScanResult/onCameraGrant/onCameraReject） |      同 Scanner      |              |

#### ScanUtil（非扫码页面调用）

|      方法      |         用例         |         预期         |
|:------------:|:------------------:|:------------------:|
|    scanUri    |   本地图片 uri   |  Promise resolve 识别值  |
|    scanUrl    |   有效网络二维码   |  Promise resolve 识别值  |
|    scanUrl    |   无效地址 / 非 200   |  reject 并带 'request image failed, code: xxx'  |
|  scanPixelMap  |    传入 PixelMap    |  Promise resolve 识别值  |
|    连点多次    |   同一图连续触发 2 次以上   |  按触发顺序排队，每次各自返回，互不交错  |

***

### 异常与边界用例

|            名称            |              预期              |
|:------------------------:|:----------------------------:|
|       摄像头权限拒绝       |  onCameraReject 回调，UI 提示，无崩溃  |
|    扫码识别不了 / 没反应    |  disableCheckArea=true 后可识别  |
|      二维码为微信小程序码      |  不识别，属正常表现（文档已注明）  |
|        图像变形        |  按设备宽高比设置 defaultWidth/Height 后恢复  |
|    网络图片地址无效 / 非 200    |  ScanUtil reject 明确错误码，UI 显示失败  |
|      写缓存失败（磁盘满等）      |  扫码返回失败，不泄漏 fd，下次扫码不受影响  |

***

### 复现步骤要点

#### 单码/多码自定义组件大小

1. Index.ets 中 Scanner 尾部的 `.layoutWeight(1)` 改为 `.width(320).height(240)`；多码同理改 ProScanPage.ets 中 ProScanner 尾部（该处已有注释掉的 `.height(300)` 可直接启用）。
2. 若预览变形，给组件传 `defaultWidth/defaultHeight`，比例贴近组件实际宽高比（文档 FAQ：不要求精准，用于视频流宽高比与坐标换算）。
3. 验证点：组件按给定尺寸显示；扫描线、四个角、按钮布局不错位；单码扫码成功；多码扫码成功且标志点与实际码位置对应（标志点偏移 = defaultWidth/Height 与实际比例不符）。

#### 单码/多码沉浸式

1. 默认 `safeAreaType=[SafeAreaType.SYSTEM]`、`safeAreaEdge=[SafeAreaEdge.BOTTOM]`，根容器 expandSafeArea 生效：预览延伸至导航栏/状态栏区域，遮罩与按钮铺满全屏。
2. 对照组：给组件传 `safeAreaType: []`（Index.ets 注释参数区已有现成示例，取消注释即可），观察预览缩回安全区内、遮罩不再延伸。
3. 验证点：两种配置下相机均能启动并正常扫码（组件已兼容安全区下可见比例达不到 1 的场景）。
