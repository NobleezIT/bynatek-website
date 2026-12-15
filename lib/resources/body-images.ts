export const maxBodyImages = 8;
export const maxImageBytes = 75_000;

export function splitResourceBody(body: string) {
  return body.split(/(\[\[image:[a-f0-9-]{36}\]\])/g).map((text) => ({
    text,
    imageId: /^\[\[image:([a-f0-9-]{36})\]\]$/.exec(text)?.[1],
  }));
}

export type BodyImage = { data: string; alt: string };
