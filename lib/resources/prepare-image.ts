import { maxImageBytes } from "./body-images";

export async function prepareBodyImage(file: File) {
  if (!["image/jpeg", "image/png", "image/webp"].includes(file.type) || file.size > 10_000_000) {
    throw new Error("Choose a JPG, PNG or WebP image under 10 MB.");
  }

  const bitmap = await createImageBitmap(file);
  try {
    const canvas = document.createElement("canvas");
    let width = Math.min(1400, bitmap.width);
    const context = canvas.getContext("2d", { alpha: false });
    if (!context) throw new Error("Could not prepare this image.");
    for (let attempt = 0; attempt < 6; attempt++) {
      canvas.width = width;
      canvas.height = Math.max(1, Math.round(width * bitmap.height / bitmap.width));
      context.fillStyle = "#ffffff";
      context.fillRect(0, 0, canvas.width, canvas.height);
      context.drawImage(bitmap, 0, 0, canvas.width, canvas.height);
      const data = canvas.toDataURL("image/jpeg", 0.82).slice("data:image/jpeg;base64,".length);
      if (data && data.length <= maxImageBytes * 4 / 3) return data;
      width = Math.max(1, Math.floor(width * 0.75));
    }
    throw new Error("This image could not be reduced to the upload limit.");
  } finally {
    bitmap.close();
  }
}
