/**
 * customScan 是进程级单例会话，扫码页与多码页组件共用同一个会话。
 * 页面切换时，被覆盖页面的隐藏释放回调晚于新页面的启动（覆盖式转场下可见比例阶跃跳变），
 * 若不做归属检查，旧页面的 releaseScan 会把新页面刚启动的会话拆掉，导致相机暂停。
 * 通过记录当前持有会话的组件，非持有者的释放直接跳过。
 */
let owner: Object | null = null

export function claimScanSession(component: Object): void {
  owner = component
}

export function isScanSessionOwner(component: Object): boolean {
  return owner === component
}

export function releaseScanSession(component: Object): void {
  if (owner === component) {
    owner = null
  }
}
