import { ImageUtil } from './ImageUtil'
import { detectBarcode, scanBarcode, scanCore } from '@kit.ScanKit'
import { BusinessError } from '@kit.BasicServicesKit'
import { common } from '@kit.AbilityKit'

// 同一时间只识别一张图片：写缓存与识码整体串行。
// 缓存文件名固定，识码期间不允许下一次写入覆盖它。
let scanChain: Promise<void> = Promise.resolve()

/**
 * @author coner
 * @data 2024/8/8 23:36
 */
export class ScanUtil {
  /**
   * 扫描网络url
   * @param url
   */
  static async scanUrl(context: common.UIAbilityContext, url: string, options: scanBarcode.ScanOptions = {
    scanTypes: [scanCore.ScanType.ALL],
    enableMultiMode: true,
    enableAlbum: true
  }): Promise<string> {
    // 下载、解码、编码不碰缓存文件，放在互斥锁之外
    const imgBuffer = await ImageUtil.encodeImageUrl(url)
    return ScanUtil.scanBuffer(context, imgBuffer, options)
  }

  /**
   * 扫描图片PixelMap
   * @param pixelMap
   */
  static async scanPixelMap(context: common.UIAbilityContext, pixelMap: PixelMap, options: scanBarcode.ScanOptions = {
    scanTypes: [scanCore.ScanType.ALL],
    enableMultiMode: true,
    enableAlbum: true
  }): Promise<string> {
    const imgBuffer = await ImageUtil.encodePixelMap(pixelMap)
    return ScanUtil.scanBuffer(context, imgBuffer, options)
  }

  /**
   * 写入缓存并识码。整段过程互斥：前一张图片识码结束前，后一张不会写缓存。
   * 多个请求按先后顺序排队执行，每个请求都会得到自己的结果。
   */
  private static async scanBuffer(context: common.UIAbilityContext, imgBuffer: ArrayBuffer,
    options: scanBarcode.ScanOptions): Promise<string> {
    const task = scanChain.then(async () => {
      const uri = await ImageUtil.writeScanCache(context, imgBuffer)
      return ScanUtil.scanUri(uri, options)
    })
    // 无论成败都放行下一个，单个请求失败不会卡住队列
    scanChain = task.then(() => {
    }, () => {
    })
    return task
  }

  /**
   * 扫描uri
   * @param uri
   * @param options
   */
  static scanUri(uri: string, options: scanBarcode.ScanOptions = {
    scanTypes: [scanCore.ScanType.ALL],
    enableMultiMode: true,
    enableAlbum: true
  }): Promise<string> {
    return new Promise((resolve, reject) => {
      // 定义识码参数inputImage，其中uri为picker选择图片
      let inputImage: detectBarcode.InputImage = { uri: uri }
      // 调用图片识码接口
      detectBarcode.decode(inputImage, options).then((result: Array<scanBarcode.ScanResult>) => {
        if (result != undefined) {
          let scanCodeRect = result[0]?.scanCodeRect;
          if (scanCodeRect != undefined) {
            if (result[0]?.originalValue != undefined) {
              resolve(result[0]?.originalValue ?? '')
            } else {
              reject('scan error')
            }
            return
          }
        }
        reject('scan error')
      }).catch((error: BusinessError) => {
        reject(error.message)
      })
    })
  }
}