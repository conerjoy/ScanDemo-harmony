/**
 * @author 610965
 * @data 2024/8/8 9:35
 */
import { http } from '@kit.NetworkKit'
import { image } from '@kit.ImageKit'
import { BusinessError } from '@kit.BasicServicesKit'
import common from '@ohos.app.ability.common';
import { fileIo, fileUri } from '@kit.CoreFileKit';

const scanImageName = 'scan-step.jpg' // 沙盒内固定名称图片文件
let saveChain: Promise<string> = Promise.resolve('') // 串行化写缓存，避免固定文件名并发覆盖

export class ImageUtil {
  static async saveImageByUrl(context: common.UIAbilityContext, url: string): Promise<string> {
    const pixelMap = await urlToPixelMap(url)
    return ImageUtil.saveImageByPixelMap(context, pixelMap)
  }

  static async saveImageByPixelMap(context: common.UIAbilityContext, pixelMap: PixelMap): Promise<string> {
    const uri = await ImageUtil.createImageFile(context, pixelMap)
    return uri
  }

  static async createImageFile(context: common.UIAbilityContext, pixelMap: PixelMap): Promise<string> {
    const imgBuffer = await ImageUtil.transferPixelMap2Buffer(pixelMap)
    return ImageUtil.writeScanCache(context, imgBuffer)
  }

  /**
   * 下载网络图片并编码成 jpeg 字节，不写缓存文件。
   * 供 ScanUtil 在识码互斥锁之外完成耗时的网络与编码工作。
   */
  static async encodeImageUrl(url: string): Promise<ArrayBuffer> {
    const pixelMap = await urlToPixelMap(url)
    return ImageUtil.transferPixelMap2Buffer(pixelMap)
  }

  /**
   * 将 PixelMap 编码成 jpeg 字节，不写缓存文件。调用方传入的 pixelMap 不会被释放。
   */
  static async encodePixelMap(pixelMap: PixelMap): Promise<ArrayBuffer> {
    return ImageUtil.transferPixelMap2Buffer(pixelMap)
  }

  /**
   * 写入固定文件名的扫码缓存。写盘本身串行化，同一时刻只允许一个写入流程。
   * 注意：只保证写入之间不交错；写入到识码结束的整段互斥由 ScanUtil 负责。
   */
  static async writeScanCache(context: common.UIAbilityContext, buffer: ArrayBuffer): Promise<string> {
    const task = saveChain.then(async () => {
      const file: fileIo.File = await fileIo.open(context.cacheDir + '/' + scanImageName,
        fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC);
      let written = 0
      try {
        // fileIo.write 可能部分写入，写不满就报错，避免拿截断的坏图片去识码
        written = await fileIo.write(file.fd, buffer);
        if (written !== buffer.byteLength) {
          throw new Error('write scan cache incomplete: ' + written + '/' + buffer.byteLength)
        }
      } finally {
        try {
          await fileIo.close(file.fd);
        } catch (err) {
          console.warn('close scan cache file failed: ' + JSON.stringify(err))
        }
      }
      return fileUri.getUriFromPath(file.path)
    })
    saveChain = task.catch(() => '')
    return task
  }

  // 将pixelMap转成图片格式
  static transferPixelMap2Buffer(pixelMap: image.PixelMap): Promise<ArrayBuffer> {
    return new Promise((resolve, reject) => {
      /**
       * 设置打包参数
       * format：图片打包格式，只支持 jpg 和 webp
       * quality：JPEG 编码输出图片质量
       * bufferSize：图片大小，默认 10M
       */
      let packOpts: image.PackingOption = { format: 'image/jpeg', quality: 98 };
      // 创建ImagePacker实例
      const imagePackerApi = image.createImagePacker();
      imagePackerApi.packing(pixelMap, packOpts).then((buffer: ArrayBuffer) => {
        imagePackerApi.release()
        resolve(buffer);
      }).catch((err: BusinessError) => {
        imagePackerApi.release()
        reject(new Error('packing image failed: ' + JSON.stringify(err)))
      })
    })
  }
}

export function getPixelMapInt32ArrayData(pixelMap: PixelMap): Promise<Int32Array> {
  return new Promise<Int32Array>((resolve, reject) => {
    // 读取新创建的PixelMap
    let pixelBytesNumber: number = pixelMap.getPixelBytesNumber()
    console.log('getPixelMapInt32ArrayData pixelBytesNumber: ' + pixelBytesNumber);
    let readPixelsToBuffer = new ArrayBuffer(pixelBytesNumber);
    let readPixelsToUnit8Arr: Int32Array = new Int32Array(readPixelsToBuffer);
    pixelMap.readPixelsToBuffer(readPixelsToBuffer, (InfoErr, InfoData) => {
      if (InfoErr) {
        console.warn('getPixelMapInt32ArrayData error code is  ' + InfoErr.code);
        console.warn('getPixelMapInt32ArrayData error msg is ' + InfoErr.message);
        reject(InfoErr)
      } else {
        console.log('getPixelMapInt32ArrayData success');
        console.log('getPixelMapInt32ArrayData readPixelsToUnit8Arr size:' + readPixelsToUnit8Arr.length);
        console.log('getPixelMapInt32ArrayData readPixelsToUnit8Arr:' + JSON.stringify(readPixelsToUnit8Arr));
        resolve(readPixelsToUnit8Arr);
      }
    });
  })
}

export function urlToArrayBuffer(url: string): Promise<ArrayBuffer> {
  return new Promise<ArrayBuffer>((resolve, reject) => {
    const req = http.createHttp()
    req.request(url, { expectDataType: http.HttpDataType.ARRAY_BUFFER }).then((res) => {
      req.destroy()
      if (res.responseCode !== http.ResponseCode.OK) {
        reject(new Error('request image failed, code: ' + res.responseCode))
        return
      }
      resolve(res.result as ArrayBuffer)
    }).catch((err: BusinessError) => {
      req.destroy()
      reject(err)
    })
  })
}

export function urlToPixelMap(url: string): Promise<PixelMap> {
  return urlToArrayBuffer(url).then(async (buffer) => {
    const source: image.ImageSource = image.createImageSource(buffer)
    const pixelMap = await source.createPixelMap()
    await source.release()
    return pixelMap
  })
}

/**
 * 计算明亮度
 * @param pixelMap
 * @returns
 */
export async function calculateLuminance(pixelMap: PixelMap, precise: boolean = false): Promise<number> {
  let pixelBytesNumber: number = pixelMap.getPixelBytesNumber()
  let readPixelsToBuffer = new ArrayBuffer(pixelBytesNumber);
  await pixelMap.readPixelsToBuffer(readPixelsToBuffer)
  const unit8Pixels: Uint8Array = new Uint8Array(readPixelsToBuffer);
  let darkCount = 0
  const step = precise ? 4 : 16
  const sum = precise ? 0.25 : 0.0625
  for (let i = 0; i < unit8Pixels.length; i += step) {
    const red = unit8Pixels[i+2];
    const green = unit8Pixels[i+1];
    const blue = unit8Pixels[i];
    const alpha = unit8Pixels[i+3]
    // 计算Luminance值
    // const luminance = (0.2126 * red + 0.7152 * green + 0.0722 * blue);
    const luminance = (0.3 * red + 0.59 * green + 0.11 * blue);
    // 根据luminance值进行灰阶值分割
    if (luminance < 128) {
      // 低于128的部分为黑色
      darkCount++
    } else {
      // 高于或等于128的部分为白色
    }
  }
  return (darkCount / unit8Pixels.length) / sum
}