#include <SDL3/SDL.h>
#include <SDL3/SDL_events.h>
#include <SDL3/SDL_keycode.h>
#include <SDL3/SDL_render.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

#define WIDTH 320
#define HEIGHT 200
#define TITLE "SDL Framebuffer"

uint32_t framebuffer[WIDTH * HEIGHT];

void put_pixel(int y, int x, uint32_t color) {
  if (y < 0 || y >= HEIGHT)
    return;
  if (x < 0 || x >= WIDTH)
    return;

  framebuffer[y * WIDTH + x] = color;
}

int main(void) {
  SDL_Window *window;
  SDL_Renderer *renderer;
  SDL_Texture *texture;
  SDL_Event event;

  window = SDL_CreateWindow(TITLE, WIDTH * 4, HEIGHT * 4, 0);

  renderer = SDL_CreateRenderer(window, NULL);
  texture = SDL_CreateTexture(renderer, SDL_PIXELFORMAT_XRGB8888,
                              SDL_TEXTUREACCESS_STREAMING, WIDTH, HEIGHT);

  SDL_SetTextureScaleMode(texture, SDL_SCALEMODE_NEAREST);

  SDL_Init(SDL_INIT_VIDEO);
  printf("DEBUG: %s STARTED: %s\n", TITLE, SDL_GetRendererName(renderer));

  uint8_t is_running = 1;

  int x = 0;
  int y = 0;
  uint32_t color = 0;
  uint8_t red = 255;
  uint8_t green = 0;
  uint8_t blue = 0;

  // RENDER LOOP
  while (is_running) {

    put_pixel(y, x, 0);

    while (SDL_PollEvent(&event)) {
      if (event.type == SDL_EVENT_QUIT) {
        is_running = 0;
      } else if (event.type == SDL_EVENT_KEY_DOWN) {
        switch (event.key.key) {
        case SDLK_BACKSPACE:
          blue += 32;
          break;
        case SDLK_H:
          x -= 10;
          break; // left
        case SDLK_J:
          y -= 10;
          break; // up
        case SDLK_K:
          y += 10;
          break; // down
        case SDLK_L:
          x += 10;
          break; // right
        }
      }
    }

    // ==========

    color = (red << 16) | (green << 8) | blue;
    put_pixel(y, x, color);

    // ==========

    SDL_UpdateTexture(texture, NULL, framebuffer, WIDTH * sizeof(uint32_t));

    SDL_RenderClear(renderer);
    SDL_RenderTexture(renderer, texture, NULL, NULL);
    SDL_RenderPresent(renderer);
  }

  SDL_DestroyTexture(texture);
  SDL_DestroyRenderer(renderer);
  SDL_DestroyWindow(window);

  return EXIT_SUCCESS;
}

