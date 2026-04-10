import {defineConfig} from 'vite';

export default defineConfig({
    base: './',
    build: {
        rollupOptions: {
            input: {
                main: '/Cube-image-processing/',
            }
        }
    }
})